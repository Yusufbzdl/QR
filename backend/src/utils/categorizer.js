const CATEGORY_RULES = [
  {
    category: 'Elektronik',
    warrantyMonths: 24,
    keywords: [
      'kulaklık', 'kulaklik', 'telefon', 'şarj', 'sarj', 'kablo', 'mouse',
      'klavye', 'monitör', 'monitor', 'tv', 'televizyon', 'laptop', 'tablet',
      'kahve makinesi', 'blender', 'ütü', 'utu', 'süpürge', 'supurge', 'saat',
      'ssd', 'powerbank', 'hoparlör', 'hoparlor', 'airfryer',
    ],
  },
  {
    category: 'Gıda',
    warrantyMonths: 0,
    keywords: [
      'süt', 'sut', 'kahve', 'ekmek', 'peynir', 'yoğurt', 'yogurt', 'yumurta',
      'çay', 'cay', 'su', 'makarna', 'pirinç', 'pirinc', 'yağ', 'yag', 'et',
      'tavuk', 'domates', 'elma', 'muz', 'çikolata', 'cikolata', 'bisküvi',
    ],
  },
  {
    category: 'Temizlik',
    warrantyMonths: 0,
    keywords: [
      'deterjan', 'şampuan', 'sampuan', 'sabun', 'çamaşır', 'camasir',
      'bulaşık', 'bulasik', 'kağıt havlu', 'tuvalet kağıdı', 'yumuşatıcı',
      'temizleyici', 'dezenfektan',
    ],
  },
  {
    category: 'Giyim',
    warrantyMonths: 12,
    keywords: [
      'ayakkabı', 'ayakkabi', 'mont', 'ceket', 'pantolon', 'gömlek', 'gomlek',
      'tişört', 'tisort', 'kazak', 'çanta', 'canta',
    ],
  },
  {
    category: 'Sağlık',
    warrantyMonths: 0,
    keywords: ['vitamin', 'ilaç', 'ilac', 'maske', 'termometre', 'krem'],
  },
];

function normalizeProductName(name) {
  return String(name || '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

function classifyItem(name) {
  const lower = normalizeProductName(name);
  for (const rule of CATEGORY_RULES) {
    if (rule.keywords.some((kw) => lower.includes(kw))) {
      return {
        category: rule.category,
        warrantyMonths: rule.warrantyMonths,
      };
    }
  }
  return { category: 'Diğer', warrantyMonths: 0 };
}

module.exports = {
  normalizeProductName,
  classifyItem,
};
