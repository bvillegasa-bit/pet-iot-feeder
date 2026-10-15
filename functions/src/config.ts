import { getDatabase } from "firebase-admin/database";

/** Nivel monitoreado: comida (celda HX711) o agua (JSN-SR04T). */
export type Level = "food" | "water";

/** Umbrales configurables por dispositivo (`/devices/{deviceId}/config/thresholds`). */
export interface DeviceThresholds {
  /** % mínimo de comida antes de alertar. */
  food: number;
  /** % mínimo de agua antes de alertar. */
  water: number;
  /** Minutos de espera entre reenvíos de alerta del mismo tipo (anti-spam). */
  cooldownMinutes: number;
}

/** Valores por defecto si el dispositivo no define umbrales. */
export const DEFAULT_THRESHOLDS: DeviceThresholds = {
  food: numFromEnv("DEFAULT_LOW_FOOD", 15),
  water: numFromEnv("DEFAULT_LOW_WATER", 15),
  cooldownMinutes: numFromEnv("DEFAULT_COOLDOWN_MINUTES", 30),
};

/** Etiquetas en español para los mensajes. */
export const LEVEL_LABEL: Record<Level, string> = {
  food: "comida",
  water: "agua",
};

/** Tipo de evento RTDB según el nivel. */
export const EVENT_TYPE: Record<Level, string> = {
  food: "low_food",
  water: "low_water",
};

/** Lee un número de `process.env` con fallback. */
function numFromEnv(key: string, fallback: number): number {
  const raw = process.env[key];
  const parsed = raw === undefined ? NaN : Number(raw);
  return Number.isFinite(parsed) ? parsed : fallback;
}

/**
 * Lee los umbrales configurados del dispositivo.
 * Nunca lanza: si no existen o son inválidos, aplica [DEFAULT_THRESHOLDS].
 */
export async function readThresholds(
  deviceId: string,
): Promise<DeviceThresholds> {
  const snap = await getDatabase()
    .ref(`devices/${deviceId}/config/thresholds`)
    .get();
  const val = (snap.val() ?? {}) as Partial<DeviceThresholds>;
  return {
    food: typeof val.food === "number" ? val.food : DEFAULT_THRESHOLDS.food,
    water: typeof val.water === "number" ? val.water : DEFAULT_THRESHOLDS.water,
    cooldownMinutes:
      typeof val.cooldownMinutes === "number"
        ? val.cooldownMinutes
        : DEFAULT_THRESHOLDS.cooldownMinutes,
  };
}

/**
 * Obtiene el uid del dueño del dispositivo.
 * Compatible con `/info/ownerUid` (modelo actual) y `/ownerUid` (legado).
 */
export async function readOwnerUid(deviceId: string): Promise<string | null> {
  const db = getDatabase();
  const infoSnap = await db.ref(`devices/${deviceId}/info/ownerUid`).get();
  const fromInfo = infoSnap.val();
  if (typeof fromInfo === "string" && fromInfo.length > 0) return fromInfo;

  const legacySnap = await db.ref(`devices/${deviceId}/ownerUid`).get();
  const legacy = legacySnap.val();
  return typeof legacy === "string" && legacy.length > 0 ? legacy : null;
}
