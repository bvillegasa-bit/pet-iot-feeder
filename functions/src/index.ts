/**
 * PET-IoT Feeder — Cloud Functions (FCM + Email).
 *
 * Trigger principal (US-902): `onValueUpdated` sobre `/devices/{deviceId}/state`.
 * Cuando cambian `foodLevel` o `waterLevel`, se evalúan los umbrales del
 * dispositivo (`/devices/{deviceId}/config/thresholds`) y, si el nivel cae por
 * debajo, se envía push FCM (US-903) + email (US-904) respetando un cooldown
 * por (deviceId + tipo) persistido en RTDB (US-905).
 *
 * Región: us-central1 (RTDB v2).
 */
import { initializeApp } from "firebase-admin/app";
import { onValueUpdated } from "firebase-functions/v2/database";
import { logger } from "firebase-functions";

import { evaluateLevel } from "./alerts";
import { readThresholds, type Level } from "./config";

initializeApp();

/** Compara si una clave cambió entre el estado anterior y el actual. */
function changed(
  before: Record<string, unknown>,
  after: Record<string, unknown>,
  key: string,
): boolean {
  return after[key] !== undefined && before[key] !== after[key];
}

/** Convierte un valor de RTDB a número seguro. */
function toNumber(value: unknown): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
}

export const evaluateLevels = onValueUpdated(
  {
    ref: "/devices/{deviceId}/state",
    region: "us-central1",
  },
  async (event) => {
    const deviceId = event.params.deviceId;
    const before = (event.data.before.val() ?? {}) as Record<string, unknown>;
    const after = (event.data.after.val() ?? {}) as Record<string, unknown>;

    // Nodo eliminado o vacío: nada que evaluar.
    if (Object.keys(after).length === 0) return;

    const thresholds = await readThresholds(deviceId);

    const pending: Promise<void>[] = [];
    if (changed(before, after, "foodLevel")) {
      pending.push(
        evaluateLevel(
          deviceId,
          "food" as Level,
          toNumber(after.foodLevel),
          thresholds.food,
        ),
      );
    }
    if (changed(before, after, "waterLevel")) {
      pending.push(
        evaluateLevel(
          deviceId,
          "water" as Level,
          toNumber(after.waterLevel),
          thresholds.water,
        ),
      );
    }

    if (pending.length === 0) return;

    logger.debug("Evaluando niveles", { deviceId, thresholds });
    await Promise.all(pending);
  },
);
