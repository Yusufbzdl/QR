const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { z } = require('zod');
const { getStore } = require('../db/store');
const { jwtSecret } = require('../config/env');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

const registerSchema = z.object({
  email: z.string().email(),
  password: z.string().min(6),
  full_name: z.string().min(2),
});

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
});

function issueToken(user) {
  return jwt.sign({ sub: user.id, email: user.email }, jwtSecret, { expiresIn: '30d' });
}

router.post('/register', async (req, res, next) => {
  try {
    const parsed = registerSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Geçersiz kayıt bilgileri', details: parsed.error.flatten() });
    }
    const store = getStore();
    const existing = await store.findUserByEmail(parsed.data.email);
    if (existing) {
      return res.status(409).json({ error: 'Bu e-posta adresi zaten kayıtlı' });
    }
    const passwordHash = await bcrypt.hash(parsed.data.password, 10);
    const user = await store.createUser({
      email: parsed.data.email,
      passwordHash,
      fullName: parsed.data.full_name,
    });
    const token = issueToken(user);
    return res.status(201).json({
      token,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        plan_tier: user.plan_tier,
      },
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const parsed = loginSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'E-posta ve şifre gerekli' });
    }
    const store = getStore();
    const user = await store.findUserByEmail(parsed.data.email);
    if (!user) {
      return res.status(401).json({ error: 'E-posta veya şifre hatalı' });
    }
    const ok = await bcrypt.compare(parsed.data.password, user.password_hash);
    if (!ok) {
      return res.status(401).json({ error: 'E-posta veya şifre hatalı' });
    }
    const token = issueToken(user);
    return res.json({
      token,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        plan_tier: user.plan_tier,
      },
    });
  } catch (err) {
    return next(err);
  }
});

router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const user = await getStore().findUserById(req.user.id);
    if (!user) return res.status(404).json({ error: 'Kullanıcı bulunamadı' });
    return res.json({
      id: user.id,
      email: user.email,
      full_name: user.full_name,
      plan_tier: user.plan_tier,
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
