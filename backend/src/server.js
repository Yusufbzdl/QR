const { port } = require('./config/env');
const { initStore } = require('./db/store');
const { createApp } = require('./app');

async function main() {
  const store = await initStore();
  const app = createApp();
  app.listen(port, () => {
    console.log(`Dijital Fiş API http://localhost:${port} üzerinde çalışıyor (store: ${store.mode})`);
  });
}

main().catch((err) => {
  console.error('Başlatma hatası:', err);
  process.exit(1);
});
