import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dijital_fis_app/main.dart';
import 'package:dijital_fis_app/models/receipt.dart';
import 'package:dijital_fis_app/services/receipt_parser.dart';
import 'package:dijital_fis_app/services/wallet_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Dinamik QR JSON ve E-Arşiv GİB QR ayrıştırır', () {
    final jsonQr = jsonEncode({
      'receipt_id': 'RCP-20261217-8842',
      'merchant': 'Ornek Market',
      'branch_code': 'TR-34012',
      'timestamp': '2026-12-17T20:30:00Z',
      'currency': 'TRY',
      'total': 485.50,
      'tax_total': 44.10,
      'items': [
        {'name': 'Tam Yağlı Süt 1L', 'qty': 2, 'unit_price': 45.00, 'vat_rate': 1},
      ],
    });
    final r1 = ReceiptParser.parseQrContent(jsonQr);
    expect(r1.merchant, 'Ornek Market');
    expect(r1.sourceType, ReceiptSourceType.dynamicQr);
    expect(r1.total, 485.50);

    final eArsiv = ReceiptParser.parseQrContent(
      'https://earsivportal.efatura.gov.tr/verify?ettn=abc1234567&vkn=1234567890&tarih=17.12.2026&tutar=199.90',
    );
    expect(eArsiv.sourceType, ReceiptSourceType.eArsiv);
    expect(eArsiv.ettn, 'abc1234567');
    expect(eArsiv.total, 199.90);
  });

  test('OCR metnini ayrıştırır ve elektronik ürüne otomatik garanti oluşturur', () async {
    SharedPreferences.setMockInitialValues({});
    final store = WalletStore();
    await store.init();

    final ocrReceipt = ReceiptParser.parseOcrText(
      'TEKNO MERKEZ\n18.12.2026\nKablosuz Mouse 450.00\nTOPLAM 450.00',
    );
    expect(ocrReceipt.sourceType, ReceiptSourceType.ocr);
    expect(ocrReceipt.total, 450.00);

    final warranties = await store.addReceipt(ocrReceipt);
    expect(warranties.length, 1);
    expect(warranties.first.warrantyMonths, 24);

    await store.submitToAccounting(ocrReceipt.receiptId, 'Ofis');
    expect(store.findReceiptById(ocrReceipt.receiptId)?.submittedToAccounting, true);
    expect(store.exportReceiptsCsv(), contains('Fis No;Tarih;Magaza'));
  });

  testWidgets('DijitalFisApp ana sekmeleri render eder', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const DijitalFisApp());
    await tester.pumpAndSettle();

    expect(find.text('Fişlerim'), findsOneWidget);
    expect(find.text('Tara'), findsOneWidget);
    expect(find.text('Garantiler'), findsOneWidget);
    expect(find.text('Analiz'), findsOneWidget);
  });
}
