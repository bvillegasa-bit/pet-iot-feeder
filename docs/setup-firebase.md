# Guía de Configuración de Firebase desde Cero - PET-IoT Feeder

Esta guía detalla los pasos EXACTOS para crear y configurar el proyecto Firebase para **PET-IoT Feeder**, incluyendo Auth, Realtime Database (RTDB), Cloud Messaging (FCM), Cloud Functions y la integración con Flutter.

> **Importante:** Repositorio **PRIVADO**. El archivo `google-services.json` **SÍ** debe subirse a este repo (ver `.gitignore` con comentario explicativo). **NO** subas claves de servicio, tokens ni credenciales de Cloud Functions.

## 1. Prerrequisitos

- Cuenta Google activa
- Acceso a [Firebase Console](https://console.firebase.google.com/)
- [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado
- [Node.js + npm](https://nodejs.org/es) (para Firebase CLI y Cloud Functions)
- [Firebase CLI](https://firebase.google.com/docs/cli)
- [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup)
- `google-services.json` se descargará en paso 2.4

## 2. Crear Proyecto Firebase

### 2.1 Acceder a Firebase Console
1. Ir a [console.firebase.google.com](https://console.firebase.google.com/)
2. Iniciar sesión con cuenta Google

### 2.2 Crear nuevo proyecto
1. Clic en **"Agregar proyecto"**
2. **Nombre del proyecto:** `pet-iot-feeder` (o `pet-iot-feeder-ucv` si ya existe)
3. Desactivar **Google Analytics** (opcional para este proyecto académico). Si se deja activo, configurar según preferencia.
4. Clic en **"Crear proyecto"** y esperar a que finalice.

### 2.3 Configurar proyecto
Una vez creado, ingresar al proyecto desde Firebase Console.

## 3. Registrar App Android

La aplicación Android debe registrarse con el **applicationId** definido:

`pe.callao.pet_iot_feeder`

### 3.1 Agregar app Android
1. En Firebase Console → Panel principal → Clic **"Agregar app"** → Seleccionar ícono **Android**
2. Completar formulario:

| Campo | Valor |
|---|---|
| **Nombre del paquete Android** | `pe.callao.pet_iot_feeder` |
| **Apodo de la app (opcional)** | `PET-IoT Feeder` |
| **Certificado SHA-1 (opcional por ahora)** | Dejar vacío para desarrollo (se puede agregar luego con `keytool`/Flutter) |

3. Clic **"Registrar app"**

### 3.2 Descargar google-services.json

1. Tras registrar app, aparecerá pantalla **"Descargar archivo config"**
2. Descargar `google-services.json`
3. **Ubicación OBLIGATORIA:** Colocar el archivo en `android/app/google-services.json` dentro de este repositorio

```text
pet-iot-feeder/
└── android/
    └── app/
        └── google-services.json  ← aquí
```

4. Finalizar asistente con **"Siguiente"** hasta **"Continuar con la consola"**

> **Nota:** Este archivo es necesario para compilación Android. Repo es **privado**, por tanto se permite su inclusión conforme a `.gitignore` (comentado intencionalmente).

## 4. Habilitar Firebase Authentication

### 4.1 Activar método Email/Password
1. Firebase Console → **Authentication** → **Método de inicio de sesión**
2. Seleccionar **Correo electrónico/contraseña**
3. Habilitar **"Habilitar"**
4. **Guardar**

### 4.2 (Opcional) Google Sign-In
Para habilitar Google en futuras iteraciones (US-104), activar **Google** y completar configuraciones. **No requerido** en esta fase.

## 5. Configurar Firebase Realtime Database (RTDB)

**CRÍTICO:** Debe ser **Realtime Database**, NO Firestore.

### 5.1 Crear base de datos
1. Firebase Console → **Realtime Database** → **Crear base de datos**
2. **Ubicación:** Elegir región más cercana (ej. `us-central1`, `europe-west1`). Mantener coherente.
3. **Modo de seguridad inicial:** Seleccionar **"Comenzar en modo de prueba"** (permite lectura/escritura abiertas temporalmente para desarrollo inicial)
4. Clic **"Habilitar"**

> **ADVERTENCIA:** Modo prueba expira. **OBLIGATORIO** aplicar reglas de producción del apartado 5.2 antes de despliegue/test con usuarios reales.

### 5.2 Aplicar Reglas de Seguridad (mínimas)

1. Ir a **Realtime Database** → Pestaña **Reglas**
2. Reemplazar contenido con reglas sugeridas (ajustar si es necesario):

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "$uid === auth.uid",
        ".write": "$uid === auth.uid"
      }
    },
    "devices": {
      "$deviceId": {
        ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        "state": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null || true"
        },
        "events": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null || true"
        },
        "schedules": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        },
        "info": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        }
      }
    }
  }
}
```

3. Clic **"Publicar"**

**Explicación:** `state` y `events` permiten escritura **sin auth** desde **Firebase-ESP-Client** (ESP32). Resto requiere autenticación y que el `uid` esté vinculado al `deviceId`.

## 6. Habilitar Firebase Cloud Messaging (FCM)

FCM se habilita automáticamente con Firebase. Para obtener tokens y enviar notificaciones:

1. Firebase Console → **Cloud Messaging**
2. Verificar que aparece **"Estado: Habilitado"**
3. (Opcional) Configurar **credenciales de servidor** si se usa envío vía API externa. Para Cloud Functions con Admin SDK **NO** es necesario generar clave manualmente.

**Para app Flutter:** Se usará `firebase_messaging` para obtener `fcmToken` y guardarlo en RTDB (`/users/{uid}/fcmToken`).

## 7. Configurar Firebase CLI & FlutterFire CLI

### 7.1 Instalar Firebase CLI
Abrir terminal (PowerShell/CMD) y ejecutar:

```bash
npm install -g firebase-tools
```

Verificar instalación:

```bash
firebase --version
```

Login:

```bash
firebase login
```

### 7.2 Instalar FlutterFire CLI
```bash
dart pub global activate flutterfire_cli
```

Agregar `dart pub global` al PATH si no está (Windows: añadir `%LOCALAPPDATA%\Pub\Cache\bin`).

Verificar:

```bash
flutterfire --version
```

## 8. Configurar FlutterFire en el Proyecto

**Desde la raíz del repo** (`pet-iot-feeder/`):

```bash
cd C:\Users\BernabeA.LAPTOP-KB1N2IHM\BERNA\UCV\VIII CICLO\GESTIÓN DE IOT\pet-iot-feeder
flutterfire configure
```

FlutterFire CLI mostrará proyectos Firebase disponibles. Seleccionar **pet-iot-feeder**.

Seleccionar plataformas: **Android** (marcar). iOS opcional (no requerido).

Esto generará:

- `lib/firebase_options.dart` (configuración para Flutter)
- Vinculará `google-services.json` con proyecto correctamente

**Verificar:** `lib/firebase_options.dart` debe existir tras ejecución.

## 9. Inicializar Cloud Functions

Desde raíz del repositorio:

```bash
firebase init functions
```

Respuestas sugeridas:

| Pregunta | Respuesta |
|---|---|
| **Which language would you like to use?** | `TypeScript` |
| **Do you want to use ESLint?** | `No` (o Sí según equipo) |
| **Do you want to install dependencies with npm?** | `Yes` |
| **Do you want to use an existing project?** | `Use an existing project` → seleccionar `pet-iot-feeder` |

Se creará carpeta `functions/` con:

- `functions/package.json`
- `functions/src/index.ts`
- `functions/tsconfig.json`
- `functions/.gitignore`

**NO commitear:** `functions/node_modules/`, `.env`, claves.

## 10. Cloud Function Ejemplo: Alerta FCM + Email por Nivel Bajo

Crear función trigger en `functions/src/index.ts`. Ejemplo funcional mínimo (adaptar a modelo de datos real).

```typescript
import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import * as nodemailer from "nodemailer";

admin.initializeApp();

const transporter = nodemailer.createTransport({
  service: "gmail",
  auth: {
    user: functions.config().email?.user,
    pass: functions.config().email?.pass, // App Password
  },
});

// Evitar reenvíos con cooldown simple (30 min) vía RTDB flag opcional
export const onLowLevelAlert = functions.database
  .ref("/devices/{deviceId}/state")
  .onUpdate(async (change, context) => {
    const before = change.before.val();
    const after = change.after.val();
    const deviceId = context.params.deviceId;

    // TODO: Obtener umbrales desde /devices/{deviceId}/config o usuario
    const THRESH_FOOD = 15; // %
    const THRESH_WATER = 15; // %

    // Detectar baja de comida
    if (after.foodLevel < THRESH_FOOD && before.foodLevel >= THRESH_FOOD) {
      await sendAlert(deviceId, "comida", after.foodLevel);
    }

    // Detectar baja de agua
    if (after.waterLevel < THRESH_WATER && before.waterLevel >= THRESH_WATER) {
      await sendAlert(deviceId, "agua", after.waterLevel);
    }

    return null;
  });

async function sendAlert(deviceId: string, tipo: string, nivel: number) {
  // TODO: Obtener ownerUid, email, fcmToken desde RTDB
  // Enviar FCM: admin.messaging().sendToDevice(token, payload)
  // Enviar email: transporter.sendMail({...})
  functions.logger.info(`ALERTA [${deviceId}] ${tipo} bajo: ${nivel}%`);
}
```

**Configurar email (Gmail App Password):**

```bash
firebase functions:config:set email.user="tuemail@gmail.com" email.pass="app-password-16-caracteres"
```

**Desplegar:**

```bash
cd functions
npm run build
firebase deploy --only functions
```

> **Recomendado:** Usar `SendGrid`, `Resend`, `Mailgun` u otro SMTP en lugar de Gmail para evitar limitaciones. Mantener credenciales fuera de código.

## 11. Estructura Final Esperada

Tras completar todos los pasos:

```text
pet-iot-feeder/
├── .gitignore
├── README.md
├── android/
│   └── app/
│       └── google-services.json  ← subido (privado)
├── lib/
│   ├── firebase_options.dart     ← generado por flutterfire
│   └── (estructura MVVM)
├── docs/
│   ├── arquitectura.md
│   ├── backlog.md
│   └── setup-firebase.md
└── functions/
    ├── package.json
    ├── src/
    │   └── index.ts
    ├── tsconfig.json
    └── .gitignore
```

## 12. Checklist de Verificación

- [ ] Proyecto Firebase `pet-iot-feeder` creado
- [ ] App Android registrada con `pe.callao.pet_iot_feeder`
- [ ] `google-services.json` descargado y ubicado en `android/app/`
- [ ] Authentication → Email/Password habilitado
- [ ] RTDB creado (modo prueba inicial) con reglas publicadas
- [ ] FCM habilitado
- [ ] `flutterfire configure` ejecutado → `firebase_options.dart` generado
- [ ] `firebase init functions` ejecutado (TS + npm)
- [ ] Cloud Functions build/deploy probado (opcional ahora)
- [ ] `google-services.json` **incluido** en git (repo privado) — verificar con `git status`
- [ ] **SIN** subir `.env`, `node_modules/`, claves de servicio

## 13. Notas Importantes

- **RTDB > Firestore:** Justificado por compatibilidad Firebase-ESP-Client (mobizt) y streaming IoT.
- **Horarios locales ESP32:** App solo programa/consulta. Ejecución independiente de internet.
- **Seguridad:** Endurecer reglas RTDB al pasar a integración con múltiples dispositivos/usuarios.
- **Email:** Usar **App Password** para Gmail o proveedor transaccional.
- **ESP32:** Usará `Firebase-ESP-Client` con configuración desde secrets/credenciales propias (NO usar `google-services.json`).
- **Testing:** Validar FCM + email con dispositivo físico Android.

## 14. Referencias Oficiales

- [Firebase Console](https://console.firebase.google.com/)
- [FlutterFire Setup](https://firebase.google.com/docs/flutter/setup)
- [Firebase Auth](https://firebase.google.com/docs/auth)
- [Realtime Database](https://firebase.google.com/docs/database)
- [Cloud Messaging](https://firebase.google.com/docs/cloud-messaging)
- [Cloud Functions](https://firebase.google.com/docs/functions)
- [Firebase-ESP-Client (mobizt)](https://github.com/mobizt/Firebase-ESP-Client)