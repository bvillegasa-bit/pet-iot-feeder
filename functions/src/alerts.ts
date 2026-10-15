import { getDatabase } from "firebase-admin/database";
import { logger } from "firebase-functions";
import {
  EVENT_TYPE,
  LEVEL_LABEL,
  readOwnerUid,
  readThresholds,
  type Level,
} from "./config";
import { sendPush } from "./notifications";
import { isEmailConfigured, sendAlertEmail } from "./email";

interface UserRecord {
  email?: string;
  displayName?: string;
  fcmToken?: string;
}

/**
 * Evalúa un nivel concreto y, si está por debajo del umbral y no hay cooldown
 * activo, envía FCM + email (US-903/904), aplica el cooldown persistido en
 * RTDB (US-905) y registra el evento de alerta en el historial (US-502).
 */
export async function evaluateLevel(
  deviceId: string,
  level: Level,
  value: number,
  threshold: number,
): Promise<void> {
  if (value >= threshold) return;

  const db = getDatabase();
  const thresholds = await readThresholds(deviceId);
  const cooldownMinutes = Math.max(0, thresholds.cooldownMinutes);

  // --- US-905: cooldown por (deviceId + tipo de alerta) --------------------
  const cooldownRef = db.ref(`devices/${deviceId}/alerts/cooldown/${level}`);
  const now = Date.now();
  const lastSnap = await cooldownRef.get();
  const last = toNumber(lastSnap.val());
  const cooldownMs = cooldownMinutes * 60_000;
  if (last > 0 && now - last < cooldownMs) {
    logger.info("Cooldown activo, se omite alerta", {
      deviceId,
      level,
      remainingMs: cooldownMs - (now - last),
    });
    return;
  }

  // --- US-903: destinatario (token FCM + email) ----------------------------
  const ownerUid = await readOwnerUid(deviceId);
  if (!ownerUid) {
    logger.warn("Dispositivo sin ownerUid: no se puede notificar", { deviceId });
    return;
  }

  const userSnap = await db.ref(`users/${ownerUid}`).get();
  const user = (userSnap.val() ?? {}) as UserRecord;
  const deviceName = await readDeviceName(deviceId);

  const label = LEVEL_LABEL[level];
  const title = `Nivel de ${label} bajo`;
  const body =
    `El nivel de ${label} de "${deviceName}" está en ${value}% ` +
    `(umbral ${threshold}%). Reabastece el depósito.`;

  // Marca el cooldown ANTES de enviar para evitar reenvíos en ráfaga.
  await cooldownRef.set(now);

  if (user.fcmToken) {
    await sendPush({
      token: user.fcmToken,
      title,
      body,
      data: {
        deviceId,
        type: EVENT_TYPE[level],
        level: String(value),
        threshold: String(threshold),
      },
    });
  } else {
    logger.warn("Usuario sin fcmToken: se omite push", { ownerUid });
  }

  if (user.email && isEmailConfigured()) {
    await sendAlertEmail({
      to: user.email,
      deviceName,
      deviceId,
      level,
      value,
      threshold,
    });
  }

  // --- Historial de alertas (US-502) ---------------------------------------
  await db.ref(`devices/${deviceId}/events/${now}_alert`).set({
    type: EVENT_TYPE[level],
    origin: "system",
    timestamp: now,
    detail: body,
    success: true,
  });
}

/** Nombre legible del dispositivo (`/info/name` con fallback al deviceId). */
async function readDeviceName(deviceId: string): Promise<string> {
  const snap = await getDatabase().ref(`devices/${deviceId}/info/name`).get();
  const name = snap.val();
  return typeof name === "string" && name.length > 0 ? name : deviceId;
}

/** Convierte valores RTDB (number|string|null) a número seguro. */
function toNumber(value: unknown): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
}
