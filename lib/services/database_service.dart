import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

class DatabaseService {
  static final FirebaseDatabase db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://the-best-ranking-player-default-rtdb.firebaseio.com',
  );

  static Future<Map<String, String>> getSexoOptions() async {
    try {
      final snapshot = await db.ref('Sexo').get();
      if (snapshot.exists && snapshot.value != null) {
        final data = Map<String, dynamic>.from(snapshot.value as Map);
        return data.map((key, value) => MapEntry(key, value.toString()));
      }
    } catch (e) {
      // fallback si falla la conexión
    }
    return {'Masculino': 'M', 'Femenino': 'F'};
  }
}
