-- ============================================================================
-- Mini-CRM de Enriquecimiento y Calificación de Leads (Secure-by-Design)
-- Archivo: supabase/schema.sql
-- Motor: PostgreSQL (Supabase)
-- Propósito: Ejecutar una sola vez sobre el esquema public vacío.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Tablas de negocio (aisladas por user_id)
-- ----------------------------------------------------------------------------

-- Empresas enriquecidas a partir de dominios corporativos.
-- UNIQUE (user_id, dominio) evita duplicados dentro de una misma cuenta sin
-- revelar si otro usuario ya registró ese mismo dominio.
CREATE TABLE public.companies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  dominio TEXT NOT NULL,
  nombre_empresa TEXT,
  descripcion_web TEXT,
  datos_extra_json JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT companies_user_dominio_unique UNIQUE (user_id, dominio)
);

-- Prospectos comerciales (leads).
-- company_id usa ON DELETE SET NULL para conservar el lead si se borra la empresa
-- y permitir correos gratuitos (ej. gmail.com) sin empresa asociada.
-- CHECK garantiza reglas de negocio desde la base de datos.
CREATE TABLE public.leads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  company_id UUID REFERENCES public.companies(id) ON DELETE SET NULL,
  nombre_contacto TEXT NOT NULL,
  email TEXT NOT NULL,
  cargo TEXT,
  lead_score INT DEFAULT 0
    CONSTRAINT leads_score_range CHECK (lead_score >= 0 AND lead_score <= 100),
  estado_pipeline TEXT NOT NULL DEFAULT 'nuevo'
    CONSTRAINT leads_estado_pipeline_check CHECK (
      estado_pipeline IN ('nuevo', 'contactado', 'reunion_agendada', 'descartado')
    ),
  created_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT leads_user_email_unique UNIQUE (user_id, email)
);

-- Notas de seguimiento comercial escritas por el usuario.
-- ON DELETE CASCADE elimina las notas si se borra el lead, ya que pierden contexto.
CREATE TABLE public.notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  lead_id UUID NOT NULL REFERENCES public.leads(id) ON DELETE CASCADE,
  contenido TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Bitácora de trazabilidad y seguridad.
-- No usa FK fija en entidad_id para registrar eventos de leads, empresas o lotes
-- completos (entidad_id = NULL). El cliente autenticado solo puede leerla.
CREATE TABLE public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  accion TEXT NOT NULL,
  entidad TEXT NOT NULL,
  entidad_id UUID,
  detalles JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 2. Documentación nativa en PostgreSQL (COMMENT ON)
-- ----------------------------------------------------------------------------

COMMENT ON TABLE public.companies IS
  'Empresas enriquecidas a partir de dominios corporativos. Aislada por usuario mediante RLS.';
COMMENT ON COLUMN public.companies.user_id IS
  'Dueño del registro (FK a auth.users). Base del filtro RLS auth.uid() = user_id.';
COMMENT ON COLUMN public.companies.datos_extra_json IS
  'Metadatos variables obtenidos del dominio (país, SSL; opcional: HSTS, SPF, DMARC).';

COMMENT ON TABLE public.leads IS
  'Prospectos comerciales individuales. Aislada por usuario mediante RLS.';
COMMENT ON COLUMN public.leads.company_id IS
  'Empresa asociada; NULL si el correo es gratuito o si se elimina la empresa.';
COMMENT ON COLUMN public.leads.lead_score IS
  'Puntaje de 0 a 100 (+40 dominio corporativo, +30 cargo clave, +30 web válida).';
COMMENT ON COLUMN public.leads.estado_pipeline IS
  'Etapa comercial: nuevo, contactado, reunion_agendada o descartado.';

COMMENT ON TABLE public.notes IS
  'Notas de seguimiento comercial redactadas por el usuario sobre un lead. Se eliminan en cascada si se borra el lead.';

COMMENT ON TABLE public.audit_logs IS
  'Bitácora de trazabilidad y seguridad sin FK fija. Solo lectura (SELECT) para el cliente autenticado.';
COMMENT ON COLUMN public.audit_logs.entidad IS
  'Tipo de recurso afectado (ej. lead, company, lote_csv).';
COMMENT ON COLUMN public.audit_logs.entidad_id IS
  'ID opcional del recurso afectado; NULL para eventos de lote sin un único registro.';
COMMENT ON COLUMN public.audit_logs.detalles IS
  'Contexto variable del evento en formato JSONB.';

-- ----------------------------------------------------------------------------
-- 3. Permisos explícitos (principio de mínimo privilegio)
-- ----------------------------------------------------------------------------

-- Revoca posibles permisos automáticos previos antes de asignar solo los necesarios.
REVOKE ALL ON TABLE public.companies, public.leads, public.notes, public.audit_logs
  FROM PUBLIC, anon, authenticated, service_role;

-- Usuarios autenticados (API con sesión): CRUD en 3 tablas, solo SELECT en audit_logs.
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.companies, public.leads, public.notes
  TO authenticated;
GRANT SELECT ON TABLE public.audit_logs
  TO authenticated;

-- Rol privilegiado de servidor / n8n (omite RLS en Supabase, pero respeta estos GRANT).
-- En audit_logs no se otorga UPDATE ni DELETE para preservar la integridad del historial.
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.companies, public.leads, public.notes
  TO service_role;
GRANT SELECT, INSERT ON TABLE public.audit_logs
  TO service_role;

-- ----------------------------------------------------------------------------
-- 4. Row Level Security (RLS) y políticas anti-IDOR
-- ----------------------------------------------------------------------------

ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.leads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- companies: el usuario solo opera sobre sus propias filas.
CREATE POLICY "companies_owner_all"
  ON public.companies
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- leads: además de validar user_id, impide enlazar un lead propio al company_id de otro usuario.
CREATE POLICY "leads_owner_all"
  ON public.leads
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (
    auth.uid() = user_id
    AND (
      company_id IS NULL
      OR EXISTS (
        SELECT 1
        FROM public.companies c
        WHERE c.id = leads.company_id
          AND c.user_id = auth.uid()
      )
    )
  );

-- notes: además de validar user_id, impide crear o mover una nota hacia un lead_id ajeno.
CREATE POLICY "notes_owner_all"
  ON public.notes
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
      SELECT 1
      FROM public.leads l
      WHERE l.id = notes.lead_id
        AND l.user_id = auth.uid()
    )
  );

-- audit_logs: únicamente SELECT para el dueño. Las inserciones se realizan con service_role.
CREATE POLICY "audit_logs_owner_select"
  ON public.audit_logs
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);