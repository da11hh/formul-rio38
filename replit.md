# Dual Platform: Forms & WhatsApp Dashboard

## Project Overview
This is a dual-platform system combining:
1. **Premium Forms Platform** - Advanced form creation with lead qualification and scoring
2. **WhatsApp Dashboard** - WhatsApp conversation manager integrated with Evolution API

## Tech Stack
- **Frontend**: React 18.3 + TypeScript 5.8 + Vite 5.4
- **Backend**: Node.js 20 + Express 5.1 + TypeScript
- **Database**: PostgreSQL + Drizzle ORM 0.44.6
- **UI**: shadcn/ui (Radix UI + Tailwind CSS)
- **Routing**: Wouter 3.7.1

## Development Setup

### Installation
```bash
npm install --legacy-peer-deps
```
Note: `--legacy-peer-deps` is required due to date-fns v4 and react-day-picker peer dependency conflicts.

### Database
The project uses PostgreSQL with Drizzle ORM. Schema sync:
```bash
npm run db:push
```

### Running Development Server
```bash
npm run dev
```
Server runs on: http://localhost:5000

### Production Build
```bash
npm run build
npm start
```

## Database Schema
6 tables total:
- `forms` - Form definitions with questions and scoring
- `form_submissions` - User responses with scoring results
- `completion_pages` - Customized completion pages
- `form_templates` - Design templates
- `app_settings` - Supabase configuration (optional)
- `configurations_whatsapp` - Evolution API credentials

## Environment Variables
Required:
- `DATABASE_URL` - PostgreSQL connection string (auto-provided by Replit)

Optional (configured via UI):
- Supabase credentials (configured in /configuracoes)
- Evolution API credentials (configured in /whatsapp/settings)

## Key Features

### Forms Platform
- Drag-and-drop form editor
- Lead scoring and qualification system
- 4 pre-built templates
- Custom design editor (colors, fonts, spacing)
- Custom completion pages
- Analytics dashboard
- Public form sharing links

### WhatsApp Platform
- WhatsApp Web-like interface
- Message management (text, images, audio, video)
- Audio recording for voice notes
- Drag-and-drop media upload
- Demo mode with sample data
- Evolution API integration
- Real-time connection status

## Routes
- `/` - Forms platform home
- `/whatsapp` - WhatsApp dashboard
- `/whatsapp/settings` - Evolution API configuration

## Deployment
Configured for Replit Autoscale deployment:
- Build command: `npm run build`
- Run command: `npm start`
- Port: 5000

## Recent Updates
- 2025-10-27: Initial Replit environment setup
  - Installed dependencies with --legacy-peer-deps
  - Provisioned PostgreSQL database
  - Synced database schema with Drizzle
  - Configured Vite for Replit proxy (0.0.0.0:5000, allowedHosts: true)
  - Set up development workflow
  - Configured deployment settings
