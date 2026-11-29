// Gate G5: Zuhause/Arbeit lokal speichern und laden.
import 'package:einkaufs_optimierer/core/services/my_places_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MyPlacesService.reset();
  });

  test('Zuhause und Arbeit überleben einen Neustart', () async {
    await MyPlacesService.setHome(const Place(label: 'Bingen', latitude: 49.96, longitude: 7.9));
    await MyPlacesService.setWork(const Place(label: 'Mainz', latitude: 50.0, longitude: 8.27));
    expect(MyPlacesService.hasBoth, isTrue);

    MyPlacesService.reset(); // wie ein Neustart der App
    expect(MyPlacesService.home, isNull);
    await MyPlacesService.load();
    expect(MyPlacesService.home!.label, 'Bingen');
    expect(MyPlacesService.work!.latitude, 50.0);
    expect(MyPlacesService.work!.location.longitude, 8.27);
  });

  test('Ort löschen', () async {
    await MyPlacesService.setHome(const Place(label: 'Bingen', latitude: 49.96, longitude: 7.9));
    await MyPlacesService.setHome(null);
    MyPlacesService.reset();
    await MyPlacesService.load();
    expect(MyPlacesService.home, isNull);
    expect(MyPlacesService.hasBoth, isFalse);
  });

  test('kaputte gespeicherte Werte werden ignoriert', () {
    expect(Place.fromJson({'label': 'x', 'lat': 120, 'lon': 7}), isNull);
    expect(Place.fromJson({'label': 'x', 'lat': 'a', 'lon': 7}), isNull);
    expect(Place.fromJson('kaputt'), isNull);
  });
}
