class Player {
  final String name;
  final int wins;
  final int draws;
  final int losses;

  Player({
    required this.name,
    required this.wins,
    required this.draws,
    required this.losses,
  });

  // Calcular puntos: 3 por victoria, 2 por empate, 1 por derrota
  int get totalPoints => (wins * 3) + (draws * 2) + (losses * 1);

  // Total de juegos jugados
  int get totalGames => wins + draws + losses;

  // Porcentaje de puntaje respecto al máximo posible (ganar todos los juegos)
  double get pointsPercentage {
    final maxPoints = totalGames * 3;
    if (maxPoints == 0) {
      return 0.0;
    }
    return (totalPoints / maxPoints) * 100;
  }

  String get pointsPercentageString {
    return '${pointsPercentage.toStringAsFixed(1)}%';
  }
}
