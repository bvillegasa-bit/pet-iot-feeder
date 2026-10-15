# Reglas de Seguridad — Firebase Realtime Database (US-906)

Este documento describe las **reglas mínimas seguras** aplicadas a RTDB
(cubren US-906) y cómo desplegarlas. El archivo fuente es
[`database.rules.json`](../database.rules.json) en la raíz del repositorio.

> ⚠️ **Nota sobre el ESP32 (service account = bypass de reglas):**
> El firmware usa **Firebase-ESP-Client** autenticado con una **cuenta de
> servicio / email-password privilegiado**. Una **cuenta de servicio tiene
> acceso administrativo y *omite* por completo las reglas de seguridad** de
> RTDB. Por eso `state`, `events` y `alerts/cooldown` pueden ser escritos por
> el dispositivo **sin** una regla de escritura pública: el cliente móvil
> (usuario autenticado) queda restringido, mientras el ESP32 escribe con
> privilegios. **Nunca** expongas la clave de servicio en la app móvil.

## 1. Modelo de acceso

| Path | Lectura | Escritura |
|---|---|---|
| `/users/{uid}` | solo el propio `uid` | solo el propio `uid` |
| `/devices/{deviceId}` | solo el **dueño** (`ownerUid`/`/users/{uid}/devices`) | solo el **dueño** |
| `/devices/{deviceId}/state` | solo el dueño | ESP32 (service account, bypass) |
| `/devices/{deviceId}/telemetry` | solo el dueño | ESP32 (service account, bypass) |
| `/devices/{deviceId}/events` | solo el dueño | ESP32 (service account) |
| `/devices/{deviceId}/cmd` | solo el dueño | solo el dueño |
| `/devices/{deviceId}/schedules` | solo el dueño | solo el dueño |
| `/devices/{deviceId}/config` (thresholds) | solo el dueño | solo el dueño |
| `/devices/{deviceId}/alerts/cooldown` | solo el dueño | Cloud Functions (Admin SDK, bypass) |

La pertenencia se resuelve por
`/users/{auth.uid}/devices/{deviceId} == true` (lo escribe la app al vincular
el dispositivo en US-103). El nodo `info/ownerUid` se puede fijar al vincular.

## 2. Reglas (resumen)

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "auth != null && auth.uid === $uid",
        ".write": "auth != null && auth.uid === $uid"
      }
    },
    "devices": {
      "$deviceId": {
        ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        "cmd": {
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        },
        "schedules": {
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        },
        "config": {
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        }
      }
    }
  }
}
```

> El archivo completo y autoritativo está en `database.rules.json`. JSON no
> admite comentarios, por eso el detalle vive aquí.

## 3. Despliegue

```bash
# 1. Autenticarse y seleccionar el proyecto
firebase login
cp .firebaserc.example .firebaserc   # y editar el project id

# 2. (Opcional) Probar reglas en el emulador
firebase emulators:start --only database

# 3. Desplegar SOLO las reglas de RTDB
firebase deploy --only database
```

Tras desplegar, verifica en **Firebase Console → Realtime Database → Rules**
que las reglas publicadas coincidan con `database.rules.json`.

## 4. Endurecimiento para producción (recomendado)

- Restringir `state`/`events` también para el **propietario** (escritura solo
  del dispositivo) si la app no necesita escribirlos.
- Validar tipos/tamaños con `.validate` (p. ej. niveles 0–100).
- Rotar la cuenta de servicio del ESP32 y limitar su alcance.
- Considerar **Firebase App Check** para la app móvil.
