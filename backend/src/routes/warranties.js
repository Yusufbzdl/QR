const express = require('express');
const { z } = require('zod');
const { getStore } = require('../db/store');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

const createWarrantySchema = z.object({
  item_name: z.string().min(1),
  merchant: z.string().optional(),
  purchase_date: z.string().optional(),
  warranty_months: z.number().int().refine((v) => [12, 24, 36].includes(v)).default(24),
  receipt_fk: z.string().nullable().optional(),
  notes: z.string().nullable().optional(),
});

function enrichWarranty(w) {
  const now = new Date();
  const end = new Date(w.warranty_end_date);
  const ret = new Date(w.return_deadline_date);
  const daysLeft = Math.ceil((end - now) / (1000 * 60 * 60 * 24));
  const returnDaysLeft = Math.ceil((ret - now) / (1000 * 60 * 60 * 24));
  let status = 'active';
  if (daysLeft <= 0) status = 'expired';
  else if (daysLeft <= 30) status = 'expiring_soon';

  return {
    ...w,
    days_remaining: Math.max(0, daysLeft),
    return_days_remaining: Math.max(0, returnDaysLeft),
    can_return: returnDaysLeft > 0,
    status,
  };
}

router.get('/', async (req, res, next) => {
  try {
    const list = await getStore().listWarranties(req.user.id);
    return res.json({ warranties: list.map(enrichWarranty) });
  } catch (err) {
    return next(err);
  }
});

router.post('/', async (req, res, next) => {
  try {
    const parsed = createWarrantySchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Geçersiz garanti verisi', details: parsed.error.flatten() });
    }
    const created = await getStore().createWarranty(req.user.id, parsed.data);
    return res.status(201).json({ warranty: enrichWarranty(created) });
  } catch (err) {
    return next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const ok = await getStore().deleteWarranty(req.user.id, req.params.id);
    if (!ok) return res.status(404).json({ error: 'Garanti kaydı bulunamadı' });
    return res.json({ deleted: true });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
