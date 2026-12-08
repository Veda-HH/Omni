# Omni

Omni is the complete digital ecosystem: applications, systems, data structures, services, websites, infrastructure, and eventually self-hosted servers.

## OmniApp

**OmniApp** is the central everything-app within the Omni ecosystem. It is the primary interface for organizing, managing, and connecting the ecosystem.

Omni is the whole system. OmniApp is the central application inside it.

## Repository structure

```text
Omni/
├── OmniApp/                  # The central Omni everything-app
├── Core/
│   ├── Shared/               # Shared logic and utilities
│   └── Components/           # Reusable interface components
├── Data/
│   ├── Schemas/              # Documented data formats and schemas
│   └── Backups/              # Backup guidance; do not commit private exports
├── Infrastructure/
│   └── Hosting/              # Hosting and deployment configuration
└── Documentation/
    ├── Architecture/         # System architecture and design decisions
    └── Changelog/            # Significant ecosystem changes
```

## Guiding principles

- Keep the ecosystem in this single repository unless there is a compelling reason to change.
- Keep applications and their data portable between hosting providers.
- Prefer open formats and technologies that can be self-hosted.
- Separate application code from user data.
- Protect private information and secrets; never commit credentials or private data.
- Document architectural decisions and migration steps.
