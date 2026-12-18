const { Pool } = require('pg');
const crypto = require('crypto');
const { databaseUrl } = require('../config/env');
const { classifyItem, normalizeProductName } = require('../utils/categorizer');

class InMemoryStore {
  constructor() {
    this.mode = 'memory';
    this.users = [];
    this.receipts = [];
    this.warranties = [];
    this.qrTokens = new Map();
  }

  async findUserByEmail(email) {
    return this.users.find((u) => u.email.toLowerCase() === email.toLowerCase()) || null;
  }

  async findUserById(id) {
    return this.users.find((u) => u.id === id) || null;
  }

  async createUser({ email, passwordHash, fullName }) {
    const user = {
      id: crypto.randomUUID(),
      email: email.toLowerCase(),
      password_hash: passwordHash,
      full_name: fullName,
      plan_tier: 'free',
      created_at: new Date().toISOString(),
    };
    this.users.push(user);
    return user;
  }

  async saveQrToken({ token, payload, signature, expiresAt }) {
    this.qrTokens.set(token, { token, payload, signature, expires_at: expiresAt });
  }

  async getQrToken(token) {
    return this.qrTokens.get(token) || null;
  }

  async createReceipt(userId, receiptInput) {
    const existing = this.receipts.find(
      (r) => r.user_id === userId && r.receipt_id === receiptInput.receipt_id
    );
    if (existing) {
      return { receipt: existing, createdWarranties: [], duplicate: true };
    }

    const receiptPk = crypto.randomUUID();
    const items = (receiptInput.items || []).map((it) => {
      const { category, warrantyMonths } = classifyItem(it.name);
      const qty = Number(it.qty || 1);
      const unitPrice = Number(it.unit_price || 0);
      return {
        id: crypto.randomUUID(),
        receipt_fk: receiptPk,
        name: it.name,
        normalized_name: normalizeProductName(it.name),
        category: it.category || category,
        qty,
        unit_price: unitPrice,
        vat_rate: Number(it.vat_rate ?? 1),
        line_total: Number((qty * unitPrice).toFixed(2)),
        warrantyMonths,
      };
    });

    const receipt = {
      id: receiptPk,
      user_id: userId,
      receipt_id: receiptInput.receipt_id,
      source_type: receiptInput.source_type || 'dynamic_qr',
      merchant: receiptInput.merchant,
      branch_code: receiptInput.branch_code || null,
      ettn: receiptInput.ettn || null,
      vkn: receiptInput.vkn || null,
      timestamp: receiptInput.timestamp || new Date().toISOString(),
      currency: receiptInput.currency || 'TRY',
      total: Number(receiptInput.total || 0),
      tax_total: Number(receiptInput.tax_total || 0),
      items,
      created_at: new Date().toISOString(),
    };

    this.receipts.push(receipt);

    const createdWarranties = [];
    const purchaseDate = new Date(receipt.timestamp);
    for (const item of items) {
      if (item.warrantyMonths > 0) {
        const endDate = new Date(purchaseDate);
        endDate.setMonth(endDate.getMonth() + item.warrantyMonths);
        const returnDate = new Date(purchaseDate);
        returnDate.setDate(returnDate.getDate() + 14);

        const warranty = {
          id: crypto.randomUUID(),
          user_id: userId,
          receipt_fk: receiptPk,
          item_name: item.name,
          merchant: receipt.merchant,
          purchase_date: purchaseDate.toISOString().slice(0, 10),
          warranty_months: item.warrantyMonths,
          warranty_end_date: endDate.toISOString().slice(0, 10),
          return_deadline_date: returnDate.toISOString().slice(0, 10),
          notes: `${receipt.receipt_id} fişinden otomatik oluşturuldu`,
          created_at: new Date().toISOString(),
        };
        this.warranties.push(warranty);
        createdWarranties.push(warranty);
      }
    }

    return { receipt, createdWarranties, duplicate: false };
  }

  async listReceipts(userId, { q, from, to, sourceType } = {}) {
    let list = this.receipts.filter((r) => r.user_id === userId);
    if (sourceType) {
      list = list.filter((r) => r.source_type === sourceType);
    }
    if (from) {
      const fromTs = new Date(from).getTime();
      list = list.filter((r) => new Date(r.timestamp).getTime() >= fromTs);
    }
    if (to) {
      const toTs = new Date(to).getTime();
      list = list.filter((r) => new Date(r.timestamp).getTime() <= toTs);
    }
    if (q) {
      const needle = q.toLowerCase().trim();
      list = list.filter(
        (r) =>
          r.merchant.toLowerCase().includes(needle) ||
          r.receipt_id.toLowerCase().includes(needle) ||
          r.items.some((it) => it.name.toLowerCase().includes(needle))
      );
    }
    return list.sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp));
  }

  async getReceiptById(userId, id) {
    return this.receipts.find((r) => r.user_id === userId && r.id === id) || null;
  }

  async deleteReceipt(userId, id) {
    const idx = this.receipts.findIndex((r) => r.user_id === userId && r.id === id);
    if (idx === -1) return false;
    this.receipts.splice(idx, 1);
    return true;
  }

  async listWarranties(userId) {
    return this.warranties
      .filter((w) => w.user_id === userId)
      .sort((a, b) => new Date(a.warranty_end_date) - new Date(b.warranty_end_date));
  }

  async createWarranty(userId, input) {
    const purchaseDate = new Date(input.purchase_date || new Date());
    const months = Number(input.warranty_months || 24);
    const endDate = new Date(purchaseDate);
    endDate.setMonth(endDate.getMonth() + months);
    const returnDate = new Date(purchaseDate);
    returnDate.setDate(returnDate.getDate() + 14);

    const warranty = {
      id: crypto.randomUUID(),
      user_id: userId,
      receipt_fk: input.receipt_fk || null,
      item_name: input.item_name,
      merchant: input.merchant || 'Bilinmeyen Mağaza',
      purchase_date: purchaseDate.toISOString().slice(0, 10),
      warranty_months: months,
      warranty_end_date: endDate.toISOString().slice(0, 10),
      return_deadline_date: returnDate.toISOString().slice(0, 10),
      notes: input.notes || null,
      created_at: new Date().toISOString(),
    };
    this.warranties.push(warranty);
    return warranty;
  }

  async deleteWarranty(userId, id) {
    const idx = this.warranties.findIndex((w) => w.user_id === userId && w.id === id);
    if (idx === -1) return false;
    this.warranties.splice(idx, 1);
    return true;
  }

  async getSpendingAnalytics(userId, monthPrefix) {
    const userReceipts = this.receipts.filter((r) => {
      if (r.user_id !== userId) return false;
      if (monthPrefix) {
        return String(r.timestamp).startsWith(monthPrefix);
      }
      return true;
    });

    const byCategory = {};
    let grandTotal = 0;
    for (const r of userReceipts) {
      grandTotal += Number(r.total || 0);
      for (const it of r.items) {
        byCategory[it.category] = Number(
          ((byCategory[it.category] || 0) + Number(it.line_total || 0)).toFixed(2)
        );
      }
    }

    return {
      receipt_count: userReceipts.length,
      total_spent: Number(grandTotal.toFixed(2)),
      categories: Object.entries(byCategory)
        .map(([category, amount]) => ({ category, amount }))
        .sort((a, b) => b.amount - a.amount),
    };
  }

  async getPriceHistory(userId, itemQuery) {
    const needle = normalizeProductName(itemQuery);
    const matches = [];
    for (const r of this.receipts) {
      if (r.user_id !== userId) continue;
      for (const it of r.items) {
        if (!needle || it.normalized_name.includes(needle)) {
          matches.push({
            item_name: it.name,
            merchant: r.merchant,
            unit_price: it.unit_price,
            timestamp: r.timestamp,
            receipt_id: r.receipt_id,
          });
        }
      }
    }
    return matches.sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp));
  }
}

class PostgresStore {
  constructor(pool) {
    this.mode = 'postgres';
    this.pool = pool;
  }

  async findUserByEmail(email) {
    const { rows } = await this.pool.query(
      'SELECT * FROM users WHERE LOWER(email) = LOWER($1) LIMIT 1',
      [email]
    );
    return rows[0] || null;
  }

  async findUserById(id) {
    const { rows } = await this.pool.query('SELECT * FROM users WHERE id = $1 LIMIT 1', [id]);
    return rows[0] || null;
  }

  async createUser({ email, passwordHash, fullName }) {
    const { rows } = await this.pool.query(
      `INSERT INTO users (email, password_hash, full_name)
       VALUES (LOWER($1), $2, $3)
       RETURNING *`,
      [email, passwordHash, fullName]
    );
    return rows[0];
  }

  async saveQrToken({ token, payload, signature, expiresAt }) {
    await this.pool.query(
      `INSERT INTO qr_tokens (token, receipt_payload, signature, expires_at)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (token) DO UPDATE SET receipt_payload = $2, signature = $3, expires_at = $4`,
      [token, JSON.stringify(payload), signature, expiresAt]
    );
  }

  async getQrToken(token) {
    const { rows } = await this.pool.query('SELECT * FROM qr_tokens WHERE token = $1 LIMIT 1', [token]);
    if (!rows[0]) return null;
    return {
      token: rows[0].token,
      payload: rows[0].receipt_payload,
      signature: rows[0].signature,
      expires_at: rows[0].expires_at,
    };
  }

  async createReceipt(userId, receiptInput) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const dup = await client.query(
        'SELECT * FROM receipts WHERE user_id = $1 AND receipt_id = $2 LIMIT 1',
        [userId, receiptInput.receipt_id]
      );
      if (dup.rows[0]) {
        const full = await this.getReceiptById(userId, dup.rows[0].id);
        await client.query('ROLLBACK');
        return { receipt: full, createdWarranties: [], duplicate: true };
      }

      const { rows: recRows } = await client.query(
        `INSERT INTO receipts (user_id, receipt_id, source_type, merchant, branch_code, ettn, vkn, timestamp, currency, total, tax_total, raw_payload)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
         RETURNING *`,
        [
          userId,
          receiptInput.receipt_id,
          receiptInput.source_type || 'dynamic_qr',
          receiptInput.merchant,
          receiptInput.branch_code || null,
          receiptInput.ettn || null,
          receiptInput.vkn || null,
          receiptInput.timestamp || new Date().toISOString(),
          receiptInput.currency || 'TRY',
          Number(receiptInput.total || 0),
          Number(receiptInput.tax_total || 0),
          JSON.stringify(receiptInput),
        ]
      );
      const receipt = recRows[0];
      const items = [];
      const createdWarranties = [];
      const purchaseDate = new Date(receipt.timestamp);

      for (const it of receiptInput.items || []) {
        const { category, warrantyMonths } = classifyItem(it.name);
        const qty = Number(it.qty || 1);
        const unitPrice = Number(it.unit_price || 0);
        const lineTotal = Number((qty * unitPrice).toFixed(2));
        const { rows: itemRows } = await client.query(
          `INSERT INTO receipt_items (receipt_fk, name, normalized_name, category, qty, unit_price, vat_rate, line_total)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
           RETURNING *`,
          [
            receipt.id,
            it.name,
            normalizeProductName(it.name),
            it.category || category,
            qty,
            unitPrice,
            Number(it.vat_rate ?? 1),
            lineTotal,
          ]
        );
        items.push(itemRows[0]);

        if (warrantyMonths > 0) {
          const endDate = new Date(purchaseDate);
          endDate.setMonth(endDate.getMonth() + warrantyMonths);
          const returnDate = new Date(purchaseDate);
          returnDate.setDate(returnDate.getDate() + 14);
          const { rows: wRows } = await client.query(
            `INSERT INTO warranties (user_id, receipt_fk, item_name, merchant, purchase_date, warranty_months, warranty_end_date, return_deadline_date, notes)
             VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)
             RETURNING *`,
            [
              userId,
              receipt.id,
              it.name,
              receipt.merchant,
              purchaseDate.toISOString().slice(0, 10),
              warrantyMonths,
              endDate.toISOString().slice(0, 10),
              returnDate.toISOString().slice(0, 10),
              `${receipt.receipt_id} fişinden otomatik oluşturuldu`,
            ]
          );
          createdWarranties.push(wRows[0]);
        }
      }

      await client.query('COMMIT');
      return { receipt: { ...receipt, items }, createdWarranties, duplicate: false };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async listReceipts(userId, { q, from, to, sourceType } = {}) {
    const params = [userId];
    const where = ['r.user_id = $1'];
    if (sourceType) {
      params.push(sourceType);
      where.push(`r.source_type = $${params.length}`);
    }
    if (from) {
      params.push(from);
      where.push(`r.timestamp >= $${params.length}`);
    }
    if (to) {
      params.push(to);
      where.push(`r.timestamp <= $${params.length}`);
    }
    if (q) {
      params.push(`%${q.trim()}%`);
      const p = `$${params.length}`;
      where.push(
        `(r.merchant ILIKE ${p} OR r.receipt_id ILIKE ${p} OR EXISTS (SELECT 1 FROM receipt_items ri WHERE ri.receipt_fk = r.id AND ri.name ILIKE ${p}))`
      );
    }

    const { rows: receipts } = await this.pool.query(
      `SELECT * FROM receipts r WHERE ${where.join(' AND ')} ORDER BY r.timestamp DESC`,
      params
    );
    if (receipts.length === 0) return [];
    const ids = receipts.map((r) => r.id);
    const { rows: items } = await this.pool.query(
      'SELECT * FROM receipt_items WHERE receipt_fk = ANY($1)',
      [ids]
    );
    const byFk = new Map();
    for (const it of items) {
      if (!byFk.has(it.receipt_fk)) byFk.set(it.receipt_fk, []);
      byFk.get(it.receipt_fk).push(it);
    }
    return receipts.map((r) => ({ ...r, items: byFk.get(r.id) || [] }));
  }

  async getReceiptById(userId, id) {
    const { rows } = await this.pool.query(
      'SELECT * FROM receipts WHERE user_id = $1 AND id = $2 LIMIT 1',
      [userId, id]
    );
    if (!rows[0]) return null;
    const { rows: items } = await this.pool.query(
      'SELECT * FROM receipt_items WHERE receipt_fk = $1',
      [id]
    );
    return { ...rows[0], items };
  }

  async deleteReceipt(userId, id) {
    const res = await this.pool.query('DELETE FROM receipts WHERE user_id = $1 AND id = $2', [userId, id]);
    return res.rowCount > 0;
  }

  async listWarranties(userId) {
    const { rows } = await this.pool.query(
      'SELECT * FROM warranties WHERE user_id = $1 ORDER BY warranty_end_date ASC',
      [userId]
    );
    return rows;
  }

  async createWarranty(userId, input) {
    const purchaseDate = new Date(input.purchase_date || new Date());
    const months = Number(input.warranty_months || 24);
    const endDate = new Date(purchaseDate);
    endDate.setMonth(endDate.getMonth() + months);
    const returnDate = new Date(purchaseDate);
    returnDate.setDate(returnDate.getDate() + 14);

    const { rows } = await this.pool.query(
      `INSERT INTO warranties (user_id, receipt_fk, item_name, merchant, purchase_date, warranty_months, warranty_end_date, return_deadline_date, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)
       RETURNING *`,
      [
        userId,
        input.receipt_fk || null,
        input.item_name,
        input.merchant || 'Bilinmeyen Mağaza',
        purchaseDate.toISOString().slice(0, 10),
        months,
        endDate.toISOString().slice(0, 10),
        returnDate.toISOString().slice(0, 10),
        input.notes || null,
      ]
    );
    return rows[0];
  }

  async deleteWarranty(userId, id) {
    const res = await this.pool.query('DELETE FROM warranties WHERE user_id = $1 AND id = $2', [userId, id]);
    return res.rowCount > 0;
  }

  async getSpendingAnalytics(userId, monthPrefix) {
    const params = [userId];
    let monthFilter = '';
    if (monthPrefix) {
      params.push(`${monthPrefix}%`);
      monthFilter = `AND TO_CHAR(r.timestamp AT TIME ZONE 'UTC', 'YYYY-MM') LIKE $2`;
    }
    const { rows: totals } = await this.pool.query(
      `SELECT COUNT(*)::int AS receipt_count, COALESCE(SUM(total), 0)::float AS total_spent
       FROM receipts r WHERE r.user_id = $1 ${monthFilter}`,
      params
    );
    const { rows: categories } = await this.pool.query(
      `SELECT ri.category, SUM(ri.line_total)::float AS amount
       FROM receipt_items ri
       JOIN receipts r ON r.id = ri.receipt_fk
       WHERE r.user_id = $1 ${monthFilter}
       GROUP BY ri.category
       ORDER BY amount DESC`,
      params
    );
    return {
      receipt_count: totals[0].receipt_count,
      total_spent: totals[0].total_spent,
      categories,
    };
  }

  async getPriceHistory(userId, itemQuery) {
    const needle = `%${normalizeProductName(itemQuery)}%`;
    const { rows } = await this.pool.query(
      `SELECT ri.name AS item_name, r.merchant, ri.unit_price::float AS unit_price, r.timestamp, r.receipt_id
       FROM receipt_items ri
       JOIN receipts r ON r.id = ri.receipt_fk
       WHERE r.user_id = $1 AND ri.normalized_name LIKE $2
       ORDER BY r.timestamp DESC`,
      [userId, needle]
    );
    return rows;
  }
}

let activeStore = null;

async function initStore() {
  if (activeStore) return activeStore;
  if (databaseUrl) {
    try {
      const pool = new Pool({ connectionString: databaseUrl, connectionTimeoutMillis: 2000 });
      await pool.query('SELECT 1');
      activeStore = new PostgresStore(pool);
      return activeStore;
    } catch {
      // Fallback to in-memory store when PostgreSQL is unavailable
    }
  }
  activeStore = new InMemoryStore();
  return activeStore;
}

function getStore() {
  if (!activeStore) {
    activeStore = new InMemoryStore();
  }
  return activeStore;
}

module.exports = {
  initStore,
  getStore,
  InMemoryStore,
};
