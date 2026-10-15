# Cloud Functions — PET-IoT Feeder

Funciones serverless (Node 20 + TypeScript) que envían **alertas automáticas**
por nivel bajo de comida/agua usando **FCM** (push) y **email** (SMTP/nodemailer).

## 1. Historias de usuario cubiertas

| ID | Historia | Implementación |
|---|---|---|
| US-901 | Inicializar Cloud Functions en el repo | `functions/` versionado (TypeScript) |
| US-902 | Trigger `onValueUpdated` evalúa umbrales | `src/index.ts` → `evaluateLevels` |
| US-903 | Enviar FCM al token del usuario vinculado | `src/notifications.ts` |
| US-904 | Enviar email con plantilla HTML (ES) | `src/email.ts` |
| US-905 | Cooldown por (deviceId + tipo) | `src/alerts.ts` (`/alerts/cooldown/{food,water}`) |
| US-906 | Reglas RTDB mínimas y despliegue | `../database.rules.json` + `docs/reglas-rtdb.md` |

## 2. Flujo

```
ESP32 escribe /devices/{deviceId}/state
        │
        ▼
onValueUpdated  (RTDB v2, us-central1, ref: /devices/{deviceId}/state)
        │  compara foodLevel / waterLevel (before vs after)
        ▼
readThresholds  (/devices/{deviceId}/config/thresholds)
        │  value < threshold ?
        ▼
cooldown check  (/devices/{deviceId}/alerts/cooldown/{level}, por defecto 30 min)
        │  sin cooldown activo
        ▼
readOwnerUid    (/devices/{deviceId}/info/ownerUid, fallback /ownerUid)
        │
        ├──▶ FCM push  → /users/{uid}/fcmToken          (US-903)
        ├──▶ Email     → /users/{uid}/email (SMTP)      (US-904)
        └──▶ Evento    → /devices/{deviceId}/events/{id} (US-502)
```

## 3. Configuración SMTP

1. Copia el ejemplo y completa los valores:

   ```bash
   cp functions/.env.example functions/.env
   ```

2. Edita `functions/.env` (la **contraseña de aplicación** de Gmail, no la real):

   ```
   SMTP_HOST=smtp.gmail.com
   SMTP_PORT=587
   SMTP_SECURE=false
   SMTP_USER=tu-correo@gmail.com
   SMTP_PASSWORD=xxxx xxxx xxxx xxxx
   SMTP_FROM=PET-IoT Feeder <tu-correo@gmail.com>
   ```

> ⚠️ `functions/.env` está en `.gitignore`: **nunca** se commitea.
> En producción, usa `firebase functions:secrets:set SMTP_PASSWORD` si prefieres
> Secret Manager.

## 4. Compilar y ejecutar

```bash
cd functions
npm install
npm run build          # tsc → lib/
npm run serve          # emuladores (functions + database)
```

## 5. Desplegar

```bash
# Requiere un proyecto Firebase real y `firebase login`.
cp .firebaserc.example .firebaserc   # y pon tu project id
firebase deploy --only functions
firebase deploy --only database
```

También puedes desplegar todo: `firebase deploy`.

## 6. Estructura

```
functions/
├── package.json
├── tsconfig.json
├── .env.example          # plantilla de variables SMTP (sí se commitea)
├── .gitignore            # ignora node_modules, lib, .env
└── src/
    ├── index.ts          # trigger onValueUpdated (US-902)
    ├── alerts.ts         # evaluación + cooldown + historial
    ├── config.ts         # umbrales, ownerUid, etiquetas
    ├── notifications.ts  # FCM push (US-903)
    └── email.ts          # nodemailer + plantilla HTML (US-904)
```
