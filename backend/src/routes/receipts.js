const express = require('express');
const crypto = require('crypto');
const { z } = require('zod');
const { getStore } = require('../db/store');
const { requireAuth } = require('../middleware/auth');
const {
  signQrPayload,
  verifyQrSignature,
  parseEArsivQr,
  parseOcrReceiptText,
} = require('../utils/qrCrypto');

const router = express.Router();

const itemSchema = z.object({
  name: z.string().min(1),
  qty: z.number().positive().default(1),
  unit_price: z.number().nonnegative(),
  vat_rate: z.number().nonnegative().default(1),
  category: z.string().optional(),
});

const receiptSchema = z.object({
  receipt_id: z.string().min(1),
  source_type: z.enum(['dynamic_qr', 'e_arsiv', 'ocr']).default('dynamic_qr'),
  merchant: z.string().min(1),
  branch_code: z.string().nullable().optional(),
  ettn: z.string().nullable().optional(),
  vkn: z.string().nullable().optional(),
  timestamp: z.string().optional(),
  currency: z.string().default('TRY'),
  total: z.number().nonnegative(),
  tax_total: z.number().nonnegative().default(0),
  items: z.array(itemSchema).min(1),
});

// POS kasası simülasyonu: İmzalı dinamik QR tokeni üretir
router.post('/demo-qr', async (req, res, next) => {
  try {
    const payload = req.body && req.body.receipt_id
      ? req.body
      : {
          receipt_id: `RCP-${new Date().toISOString().slice(0, 10).replace(/-/g, '')}-${Math.floor(1000 + Math.random() * 9000)}`,
          merchant: 'Ornek Market',
          branch_code: 'TR-34012',
          timestamp: new Date().toISOString(),
          currency: 'TRY',
          total: 485.5,
          tax_total: 44.1,
          items: [
            { name: 'Tam Yağlı Süt 1L', qty: 2, unit_price: 45.0, vat_rate: 1 },
            { name: 'Filtre Kahve 250g', qty: 1, unit_price: 395.5, vat_rate: 1 },
          ],
        };

    const parsed = receiptSchema.safeParse(payload);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Geçersiz fiş şeması', details: parsed.error.flatten() });
    }

    const token = `DFQ-${crypto.randomBytes(8).toString('hex').toUpperCase()}`;
    const signature = signQrPayload(parsed.data);
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    await getStore().saveQrToken({
      token,
      payload: parsed.data,
      signature,
      expiresAt,
    });

    return res.status(201).json({
      qr_content: `dfis://receipt?token=${token}&sig=${signature}`,
      token,
      signature,
      expires_at: expiresAt,
      payload: parsed.data,
    });
  } catch (err) {
    return next(err);
  }
});

router.use(requireAuth);

// Fiş listeleme & arama (ürün adı, mağaza, tarih aralığı)
router.get('/', async (req, res, next) => {
  try {
    const { q, from, to, source_type } = req.query;
    const receipts = await getStore().listReceipts(req.user.id, {
      q,
      from,
      to,
      sourceType: source_type,
    });
    return res.json({ receipts });
  } catch (err) {
    return next(err);
  }
});

// Doğrudan standart JSON fiş kaydetme
router.post('/', async (req, res, next) => {
  try {
    const parsed = receiptSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Geçersiz fiş verisi', details: parsed.error.flatten() });
    }
    const result = await getStore().createReceipt(req.user.id, parsed.data);
    return res.status(result.duplicate ? 200 : 201).json(result);
  } catch (err) {
    return next(err);
  }
});

// 1) Dinamik QR çözümleme (kısa bağlantı / token veya doğrudan JSON)
router.post('/resolve-qr', async (req, res, next) => {
  try {
    const raw = String(req.body?.qr_content || '').trim();
    if (!raw) {
      return res.status(400).json({ error: 'qr_content alanı zorunludur' });
    }

    let payload = null;
    if (raw.startsWith('{')) {
      payload = JSON.parse(raw);
    } else {
      let token = raw;
      let sig = req.body?.signature || null;
      if (raw.includes('token=')) {
        const query = raw.includes('?') ? raw.split('?')[1] : raw;
        const params = new URLSearchParams(query);
        token = params.get('token') || token;
        sig = params.get('sig') || sig;
      }
      const record = await getStore().getQrToken(token);
      if (!record) {
        return res.status(404).json({ error: 'QR token bulunamadı veya süresi doldu' });
      }
      if (new Date(record.expires_at) < new Date()) {
        return res.status(410).json({ error: 'QR token süresi dolmuş' });
      }
      if (sig && !verifyQrSignature(record.payload, sig)) {
        return res.status(403).json({ error: 'QR imza doğrulaması başarısız' });
      }
      payload = { ...record.payload, source_type: 'dynamic_qr' };
    }

    const parsed = receiptSchema.safeParse(payload);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Çözümlenen fiş verisi geçersiz', details: parsed.error.flatten() });
    }

    const result = await getStore().createReceipt(req.user.id, parsed.data);
    return res.status(result.duplicate ? 200 : 201).json(result);
  } catch (err) {
    return next(err);
  }
});

// 2) E-Arşiv / GİB QR ayrıştırma ve kaydetme
router.post('/parse-earsiv', async (req, res, next) => {
  try {
    const raw = String(req.body?.qr_content || '').trim();
    const extracted = parseEArsivQr(raw);
    const save = req.body?.save !== false;
    if (!save) {
      return res.json({ receipt: extracted });
    }
    const result = await getStore().createReceipt(req.user.id, extracted);
    return res.status(result.duplicate ? 200 : 201).json(result);
  } catch (err) {
    return res.status(400).json({ error: err.message });
  }
});

// 3) Akıllı Fiş Tarama (OCR) metni ayrıştırma ve kaydetme
router.post('/parse-ocr', async (req, res, next) => {
  try {
    const ocrText = String(req.body?.ocr_text || '').trim();
    const extracted = parseOcrReceiptText(ocrText);
    const save = req.body?.save !== false;
    if (!save) {
      return res.json({ receipt: extracted });
    }
    const result = await getStore().createReceipt(req.user.id, extracted);
    return res.status(result.duplicate ? 200 : 201).json(result);
  } catch (err) {
    return res.status(400).json({ error: err.message });
  }
});

router.get('/:id', async (req, res, next) => {
  try {
    const receipt = await getStore().getReceiptById(req.user.id, req.params.id);
    if (!receipt) return res.status(404).json({ error: 'Fiş bulunamadı' });
    return res.json({ receipt });
  } catch (err) {
    return next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const ok = await getStore().deleteReceipt(req.user.id, req.params.id);
    if (!ok) return res.status(404).json({ error: 'Fiş bulunamadı' });
    return res.json({ deleted: true });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
