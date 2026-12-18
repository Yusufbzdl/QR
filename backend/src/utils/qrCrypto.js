const crypto = require('crypto');
const { qrHmacSecret } = require('../config/env');

function signQrPayload(payload) {
  const canonical = JSON.stringify(payload);
  return crypto
    .createHmac('sha256', qrHmacSecret)
    .update(canonical)
    .digest('hex');
}

function verifyQrSignature(payload, signature) {
  if (!signature || typeof signature !== 'string') return false;
  const expected = signQrPayload(payload);
  const a = Buffer.from(expected, 'utf8');
  const b = Buffer.from(signature, 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

/**
 * Türkiye e-Arşiv / GİB yeni nesil ÖKC karekod metnini ayrıştırır.
 * Örnek formatlar:
 * - JSON: {"ettn":"...","vkn":"1234567890","tarih":"2026-12-17","tutar":485.50}
 * - URL/Query: https://earsivportal.efatura.gov.tr/...?ettn=...&vkn=...&tarih=...&tutar=...
 * - Anahtar=Değer satırları: VKN=1234567890;ETTN=...;TARIH=17.12.2026;TUTAR=485.50
 */
function parseEArsivQr(rawText) {
  const text = String(rawText || '').trim();
  if (!text) {
    throw new Error('Boş E-Arşiv karekod verisi');
  }

  let data = {};
  if (text.startsWith('{')) {
    data = JSON.parse(text);
  } else if (text.includes('?') || text.includes('&') || text.includes('=')) {
    const queryPart = text.includes('?') ? text.split('?')[1] : text;
    const normalized = queryPart.replace(/[;\n]/g, '&');
    const params = new URLSearchParams(normalized);
    for (const [k, v] of params.entries()) {
      data[k.toLowerCase()] = v;
    }
  } else {
    throw new Error('Desteklenmeyen E-Arşiv karekod formatı');
  }

  const ettn = data.ettn || data.ETTN || data.uuid || null;
  const vkn = data.vkn || data.VKN || data.tckn || null;
  const rawTotal = data.tutar || data.toplam || data.total || 0;
  const total = Number(String(rawTotal).replace(',', '.')) || 0;
  const rawDate = data.tarih || data.date || data.timestamp;
  const merchant = data.unvan || data.merchant || (vkn ? `VKN ${vkn}` : 'E-Arşiv İşletme');

  let timestamp = new Date().toISOString();
  if (rawDate) {
    const ddmmyyyy = /^(\d{2})\.(\d{2})\.(\d{4})$/.exec(String(rawDate).trim());
    if (ddmmyyyy) {
      timestamp = new Date(`${ddmmyyyy[3]}-${ddmmyyyy[2]}-${ddmmyyyy[1]}T12:00:00Z`).toISOString();
    } else {
      const parsed = new Date(rawDate);
      if (!Number.isNaN(parsed.getTime())) {
        timestamp = parsed.toISOString();
      }
    }
  }

  if (!ettn && !vkn) {
    throw new Error('E-Arşiv karekodunda ETTN veya VKN bulunamadı');
  }

  const vatEstimate = Number((total * 0.1).toFixed(2));
  return {
    receipt_id: ettn ? `GIB-${ettn.slice(0, 12).toUpperCase()}` : `GIB-${Date.now()}`,
    source_type: 'e_arsiv',
    merchant,
    branch_code: vkn ? `VKN-${vkn}` : null,
    ettn,
    vkn,
    timestamp,
    currency: data.parabirimi || data.currency || 'TRY',
    total,
    tax_total: Number(data.kdv || data.tax_total || vatEstimate),
    items: Array.isArray(data.items) && data.items.length > 0
      ? data.items
      : [
          {
            name: 'E-Arşiv Fiş Kalemi',
            qty: 1,
            unit_price: total,
            vat_rate: 10,
          },
        ],
  };
}

/**
 * Standart kağıt fiş OCR metninden mağaza, tarih, toplam tutar ve ürün kalemlerini ayrıştırır.
 */
function parseOcrReceiptText(ocrText) {
  const lines = String(ocrText || '')
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);

  if (lines.length === 0) {
    throw new Error('OCR metni boş');
  }

  const merchant = lines[0].slice(0, 60);

  let timestamp = new Date().toISOString();
  const dateRegex = /(\d{2})[./-](\d{2})[./-](\d{4})/;
  for (const line of lines) {
    const m = dateRegex.exec(line);
    if (m) {
      const parsed = new Date(`${m[3]}-${m[2]}-${m[1]}T12:00:00Z`);
      if (!Number.isNaN(parsed.getTime())) {
        timestamp = parsed.toISOString();
        break;
      }
    }
  }

  let total = 0;
  let taxTotal = 0;
  const items = [];
  const priceLineRegex = /^(.+?)\s+(?:(\d+)\s*[xX*]\s*)?(\d+[.,]\d{2})\s*(?:TL|₺)?$/;

  for (let i = 1; i < lines.length; i++) {
    const line = lines[i];
    const upper = line.toUpperCase();

    if (upper.includes('TOPLAM') && !upper.includes('KDV')) {
      const numMatch = /(\d+[.,]\d{2})/.exec(line);
      if (numMatch) total = Number(numMatch[1].replace(',', '.'));
      continue;
    }
    if (upper.includes('KDV') || upper.includes('TOPKDV')) {
      const numMatch = /(\d+[.,]\d{2})/.exec(line);
      if (numMatch) taxTotal = Number(numMatch[1].replace(',', '.'));
      continue;
    }

    const match = priceLineRegex.exec(line);
    if (match) {
      const name = match[1].replace(/[*%#]+/g, '').trim();
      const qty = match[2] ? Number(match[2]) : 1;
      const price = Number(match[3].replace(',', '.'));
      if (name.length >= 2 && price > 0) {
        items.push({
          name,
          qty,
          unit_price: Number((price / qty).toFixed(2)),
          vat_rate: 10,
        });
      }
    }
  }

  if (total === 0 && items.length > 0) {
    total = Number(
      items.reduce((acc, it) => acc + it.qty * it.unit_price, 0).toFixed(2)
    );
  }

  return {
    receipt_id: `OCR-${Date.now()}`,
    source_type: 'ocr',
    merchant,
    branch_code: null,
    timestamp,
    currency: 'TRY',
    total,
    tax_total: taxTotal,
    items: items.length > 0 ? items : [{ name: 'Okunan Fiş Kalemi', qty: 1, unit_price: total, vat_rate: 10 }],
  };
}

module.exports = {
  signQrPayload,
  verifyQrSignature,
  parseEArsivQr,
  parseOcrReceiptText,
};
