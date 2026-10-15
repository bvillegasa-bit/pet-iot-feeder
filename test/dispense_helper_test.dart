import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/core/utils/dispense_helper.dart';

void main() {
  test('foodPortions convierte gramos a porciones (mínimo 1)', () {
    // 50 g por porción (espejo de FOOD_PORTION_G del firmware).
    expect(DispenseHelper.foodPortions(50), 1);
    expect(DispenseHelper.foodPortions(150), 3);
    expect(DispenseHelper.foodPortions(120), 2); // 120/50 = 2.4 -> 2
    expect(DispenseHelper.foodPortions(5), 1); // redondeo a 0 => mínimo 1
    expect(DispenseHelper.foodPortions(0), 1);
  });

  test('waterPortions convierte mililitros a porciones (mínimo 1)', () {
    expect(DispenseHelper.waterPortions(50), 1);
    expect(DispenseHelper.waterPortions(100), 2);
    expect(DispenseHelper.waterPortions(30), 1); // 0.6 -> 1
    expect(DispenseHelper.waterPortions(0), 1);
  });

  test('clampAmount limita al rango de la UI (5..300)', () {
    expect(DispenseHelper.clampAmount(0), 5);
    expect(DispenseHelper.clampAmount(10), 10);
    expect(DispenseHelper.clampAmount(500), 300);
  });

  test('amountLabel usa la unidad correcta', () {
    expect(DispenseHelper.amountLabel(isFood: true, amount: 120), '120 g');
    expect(DispenseHelper.amountLabel(isFood: false, amount: 80), '80 ml');
  });
}
