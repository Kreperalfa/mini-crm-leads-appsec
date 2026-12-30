# Mini-CRM de Enriquecimiento de Leads (Secure-by-Design)

Proyecto de portafolio enfocado en la ingesta, enriquecimiento automático y calificación de leads B2B aplicando controles reales de ciberseguridad (AppSec).

## Objetivo
Desarrollar entre enero y abril de 2027 una plataforma full-stack donde los usuarios puedan gestionar y calificar prospectos de forma segura, con aislamiento de datos por cuenta, validación estricta de payloads y flujos automatizados.

## Stack previsto
- **Frontend:** Next.js (App Router, TypeScript, Tailwind CSS) + React
- **Backend / API:** Next.js Route Handlers, Zod (v4), firmas HMAC-SHA256, rate limiting y cabeceras HTTP de seguridad
- **Base de datos y Auth:** Supabase (PostgreSQL, JSONB, Auth y Row Level Security)
- **Automatización:** n8n en Docker Engine + Docker Compose (inicio en febrero)
- **Pruebas y despliegue:** Bruno y Vercel

## Modelo de base de datos
Esquema relacional multiusuario en Supabase (PostgreSQL), con aislamiento estricto por `user_id` mediante Row Level Security (RLS) y restricciones únicas compuestas por cuenta para evitar duplicados sin filtrar registros entre usuarios.

![Diagrama ER del Mini-CRM](./docs/modelo-er.png)

| Tabla | Propósito | Relaciones y permisos (RLS) |
| --- | --- | --- |
| `companies` | Empresas enriquecidas desde dominios corporativos (incluye metadatos variables en `JSONB`) | 1:N con `leads` (`ON DELETE SET NULL`). Única por `(user_id, dominio)`. CRUD solo para su dueño. |
| `leads` | Prospectos comerciales con `lead_score` (0–100) y `estado_pipeline` validados con `CHECK` | Opcionalmente vinculada a `companies` (permite correos gratuitos). Única por `(user_id, email)`. CRUD solo para su dueño. |
| `notes` | Seguimiento comercial redactado por el usuario sobre un contacto | N:1 con `leads` (`ON DELETE CASCADE`). CRUD solo para su dueño. |
| `audit_logs` | Bitácora de trazabilidad y seguridad (referencia flexible `entidad` / `entidad_id`) | Sin llave foránea fija. Cliente autenticado solo tiene `SELECT`; inserciones reservadas al servidor/n8n. |

### Archivos de documentación y base de datos
- **Diagrama fuente (DBML):** [`docs/modelo-er.dbml`](./docs/modelo-er.dbml)
- **Esquema SQL documentado (tablas, `COMMENT ON`, `GRANT` y políticas RLS):** [`supabase/schema.sql`](./supabase/schema.sql)

## Estado actual
- [x] Semana 1 (Enero): Configuración de entorno, repositorio base y práctica de JSON en JavaScript.
- [ ] Semana 2 (Enero): Esquema SQL en Supabase, Auth y políticas RLS.
- [ ] Semana 3 (Enero): Base de Next.js y autenticación.
- [ ] Semana 4 (Enero): CRUD manual de leads y notas + pruebas en Bruno.