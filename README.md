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

## Estado actual
- [x] Semana 1 (Enero): Configuración de entorno, repositorio base y práctica de JSON en JavaScript.
- [ ] Semana 2 (Enero): Esquema SQL en Supabase, Auth y políticas RLS.
- [ ] Semana 3 (Enero): Base de Next.js y autenticación.
- [ ] Semana 4 (Enero): CRUD manual de leads y notas + pruebas en Bruno.