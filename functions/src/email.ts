import nodemailer, { Transporter } from "nodemailer";
import { logger } from "firebase-functions";
import type { Level } from "./config";
import { LEVEL_LABEL } from "./config";

let cachedTransporter: Transporter | null = null;
let resolved = false;

/**
 * Crea (o reutiliza) el transporte SMTP a partir de variables de entorno
 * `SMTP_*`. Devuelve `null` si no hay credenciales configuradas.
 */
function getTransporter(): Transporter | null {
  if (resolved) return cachedTransporter;
  resolved = true;

  const host = process.env.SMTP_HOST;
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASSWORD;
  const port = Number(process.env.SMTP_PORT ?? 587);

  if (!host || !user || !pass) {
    logger.warn("SMTP no configurado (SMTP_HOST/USER/PASSWORD): se omite el email");
    cachedTransporter = null;
    return null;
  }

  cachedTransporter = nodemailer.createTransport({
    host,
    port,
    secure: process.env.SMTP_SECURE === "true" || port === 465,
    auth: { user, pass },
  });
  return cachedTransporter;
}

/** Indica si hay credenciales SMTP disponibles. */
export function isEmailConfigured(): boolean {
  return getTransporter() !== null;
}

export interface AlertEmailParams {
  to: string;
  deviceName: string;
  deviceId: string;
  level: Level;
  value: number;
  threshold: number;
}

/**
 * Envía el email de alerta (US-904) con plantilla HTML en español.
 * Devuelve `true` si el envío fue aceptado; no lanza.
 */
export async function sendAlertEmail(params: AlertEmailParams): Promise<boolean> {
  const transporter = getTransporter();
  if (!transporter) return false;

  const from = process.env.SMTP_FROM ?? process.env.SMTP_USER ?? "";
  const subject = `⚠️ PET-IoT Feeder — Nivel de ${LEVEL_LABEL[params.level]} bajo`;
  const text =
    `Hola,\n\nEl nivel de ${LEVEL_LABEL[params.level]} del dispositivo ` +
    `"${params.deviceName}" está en ${params.value}% (umbral ${params.threshold}%).\n` +
    `Reabastece el depósito para evitar que tu mascota se quede sin ${LEVEL_LABEL[params.level]}.\n\n` +
    `— PET-IoT Feeder`;

  try {
    await transporter.sendMail({
      from,
      to: params.to,
      subject,
      text,
      html: buildHtml(params),
    });
    logger.info("Email de alerta enviado", { to: params.to, level: params.level });
    return true;
  } catch (err) {
    logger.error("Fallo al enviar email", { error: String(err) });
    return false;
  }
}

/** Plantilla HTML básica en español. */
function buildHtml(params: AlertEmailParams): string {
  const emoji = params.level === "food" ? "🍖" : "💧";
  const label = LEVEL_LABEL[params.level];
  return `<!DOCTYPE html>
<html lang="es">
  <body style="margin:0;padding:0;background:#f4f5f7;font-family:Arial,Helvetica,sans-serif;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f5f7;padding:24px 0;">
      <tr>
        <td align="center">
          <table role="presentation" width="480" cellpadding="0" cellspacing="0" style="background:#ffffff;border-radius:12px;overflow:hidden;box-shadow:0 1px 4px rgba(0,0,0,0.08);">
            <tr>
              <td style="background:#4C6FFF;padding:20px 24px;color:#ffffff;">
                <h1 style="margin:0;font-size:18px;">PET-IoT Feeder</h1>
                <p style="margin:4px 0 0;font-size:13px;opacity:0.9;">Alerta automática de nivel bajo</p>
              </td>
            </tr>
            <tr>
              <td style="padding:24px;color:#1f2430;">
                <p style="margin:0 0 12px;font-size:32px;text-align:center;">${emoji}</p>
                <h2 style="margin:0 0 8px;font-size:17px;text-align:center;">
                  Nivel de ${label} bajo
                </h2>
                <p style="margin:0 0 16px;font-size:14px;line-height:1.5;text-align:center;color:#4a5160;">
                  El dispositivo <strong>${escapeHtml(params.deviceName)}</strong>
                  (${escapeHtml(params.deviceId)}) reportó un nivel de
                  <strong>${label}</strong> del <strong>${params.value}%</strong>,
                  por debajo del umbral configurado (<strong>${params.threshold}%</strong>).
                </p>
                <p style="margin:0;font-size:14px;line-height:1.5;text-align:center;color:#4a5160;">
                  Reabastece el depósito para garantizar el
                  bienestar de tu mascota.
                </p>
              </td>
            </tr>
            <tr>
              <td style="padding:16px 24px;background:#f9fafb;color:#8a90a0;font-size:12px;text-align:center;">
                Proyecto académico UCV — Gestión de IoT 2026 · Mensaje automático, no responder.
              </td>
            </tr>
          </table>
        </td>
      </tr>
    </table>
  </body>
</html>`;
}

/** Escapa caracteres peligrosos antes de inyectar en HTML. */
function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}
