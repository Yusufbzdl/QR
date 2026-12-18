const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { createApp } = require('../src/app');

let server;
let baseUrl;
let authToken;

async function request(method, path, body, token) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  return { status: res.status, data };
}

describe('Dijital Fiş ve Garanti Takip API', () => {
  before(async () => {
    const app = createApp();
    server = http.createServer(app);
    await new Promise((resolve) => server.listen(0, resolve));
    const { port } = server.address();
    baseUrl = `http://127.0.0.1:${port}`;
  });

  after(async () => {
    await new Promise((resolve) => server.close(resolve));
  });

  it('sağlık kontrolü çalışır', async () => {
    const { status, data } = await request('GET', '/health');
    assert.equal(status, 200);
    assert.equal(data.ok, true);
  });

  it('kullanıcı kaydı ve girişi yapar', async () => {
    const reg = await request('POST', '/api/auth/register', {
      email: 'test@ornek.com',
      password: 'password123',
      full_name: 'Ayşe Yılmaz',
    });
    assert.equal(reg.status, 201);
    assert.ok(reg.data.token);
    authToken = reg.data.token;
  });

  it('dinamik QR üretir, imzayı doğrular ve fişi kaydeder', async () => {
    const qrRes = await request('POST', '/api/receipts/demo-qr', {
      receipt_id: 'RCP-20261217-8842',
      merchant: 'Ornek Market',
      branch_code: 'TR-34012',
      timestamp: '2026-12-17T20:30:00Z',
      currency: 'TRY',
      total: 485.5,
      tax_total: 44.1,
      items: [
        { name: 'Tam Yağlı Süt 1L', qty: 2, unit_price: 45.0, vat_rate: 1 },
        { name: 'Filtre Kahve 250g', qty: 1, unit_price: 395.5, vat_rate: 1 },
      ],
    });
    assert.equal(qrRes.status, 201);
    assert.ok(qrRes.data.qr_content.startsWith('dfis://receipt?token='));

    const resolveRes = await request(
      'POST',
      '/api/receipts/resolve-qr',
      { qr_content: qrRes.data.qr_content },
      authToken
    );
    assert.equal(resolveRes.status, 201);
    assert.equal(resolveRes.data.receipt.merchant, 'Ornek Market');
    assert.equal(resolveRes.data.receipt.items.length, 2);
  });

  it('elektronik ürünlü fişte otomatik garanti ve 14 gün iade hatırlatıcısı oluşturur', async () => {
    const res = await request(
      'POST',
      '/api/receipts',
      {
        receipt_id: 'RCP-ELEK-1001',
        source_type: 'dynamic_qr',
        merchant: 'TeknoStore',
        timestamp: new Date().toISOString(),
        currency: 'TRY',
        total: 2499.0,
        tax_total: 416.5,
        items: [{ name: 'Bluetooth Kulaklık Pro', qty: 1, unit_price: 2499.0, vat_rate: 20 }],
      },
      authToken
    );
    assert.equal(res.status, 201);
    assert.equal(res.data.createdWarranties.length, 1);
    assert.equal(res.data.createdWarranties[0].warranty_months, 24);

    const wList = await request('GET', '/api/warranties', null, authToken);
    assert.equal(wList.status, 200);
    assert.equal(wList.data.warranties.length, 1);
    assert.equal(wList.data.warranties[0].can_return, true);
  });

  it('E-Arşiv / GİB QR ve OCR metni ayrıştırır', async () => {
    const ear = await request(
      'POST',
      '/api/receipts/parse-earsiv',
      {
        qr_content:
          'https://earsivportal.efatura.gov.tr/verify?ettn=abc12345-6789&vkn=1234567890&tarih=17.12.2026&tutar=199.90',
      },
      authToken
    );
    assert.equal(ear.status, 201);
    assert.equal(ear.data.receipt.source_type, 'e_arsiv');
    assert.equal(ear.data.receipt.ettn, 'abc12345-6789');

    const ocr = await request(
      'POST',
      '/api/receipts/parse-ocr',
      {
        ocr_text: 'MAHALLENİN BAKKALI\n17.12.2026\nTam Yağlı Süt 1L 42.50\nEkmek 2 x 10.00\nTOPLAM 62.50',
      },
      authToken
    );
    assert.equal(ocr.status, 201);
    assert.equal(ocr.data.receipt.source_type, 'ocr');
    assert.equal(ocr.data.receipt.total, 62.5);
  });

  it('harcama analizi ve ürün fiyat geçmişi döndürür', async () => {
    const spending = await request('GET', '/api/analytics/spending', null, authToken);
    assert.equal(spending.status, 200);
    assert.ok(spending.data.receipt_count >= 4);
    assert.ok(spending.data.categories.length > 0);

    const priceHist = await request('GET', '/api/analytics/price-history?item=süt', null, authToken);
    assert.equal(priceHist.status, 200);
    assert.ok(priceHist.data.history.length >= 2);
  });
});
