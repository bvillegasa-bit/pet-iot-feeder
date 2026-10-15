import { getMessaging } from "firebase-admin/messaging";
import { logger } from "firebase-functions";

export interface PushPayload {
  token: string;
  title: string;
  body: string;
  data: Record<string, string>;
}

/**
 * Envía una notificación push (US-903) al token FCM del usuario.
 * Devuelve `true` si el envío fue aceptado; no lanza para no romper el trigger.
 */
export async function sendPush(payload: PushPayload): Promise<boolean> {
  try {
    await getMessaging().send({
      token: payload.token,
      notification: {
        title: payload.title,
        body: payload.body,
      },
      data: payload.data,
      android: {
        priority: "high",
        notification: { channelId: "petiot_alerts" },
      },
    });
    logger.info("FCM enviado", { type: payload.data.type });
    return true;
  } catch (err) {
    // Token inválido/expirado u otro error de FCM: se registra y continúa.
    logger.error("Fallo al enviar FCM", { error: String(err) });
    return false;
  }
}
