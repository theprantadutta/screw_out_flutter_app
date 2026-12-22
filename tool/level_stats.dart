// Prints how hard each chapter pack plays, one line per sheet plus a
// per-chapter summary, to judge the ramp from chapter to chapter.
//
//   dart run tool/level_stats.dart                     # every pack in assets/levels
//   dart run tool/level_stats.dart --from 5 --summary
//   dart run tool/level_stats.dart --dir build/packs
//
// random-win: chance that a player tapping random free screws clears the
// sheet (100% = nobody can get stuck). hidden: screws fully under a plate
// at the start. first: free screws at the start / those that lose at once.
import 'dart:convert';
import 'dart:io';

import 'package:screw_out/game/domain/board.dart';
import 'package:screw_out/game/domain/level.dart';
import 'package:screw_out/game/engine/solver.dart';
import 'package:screw_out/game/generator/generator.dart' show hiddenScrews;
import 'package:screw_out/game/level/level_pack.dart';

void main(List<String> args) {
  var dir = 'assets/levels';
  var from = 1;
  var summaryOnly = false;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--dir':
        dir = args[++i];
      case '--from':
        from = int.parse(args[++i]);
      case '--summary':
        summaryOnly = true;
    }
  }
  final files = Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final summary = <String>[];
  for (final file in files) {
    final pack = LevelPack.fromJson((jsonDecode(file.readAsStringSync()) as Map).cast());
    if (pack.chapter < from) continue;
    final rows = [for (final l in pack.levels) _Row(l)];
    if (!summaryOnly) {
      stdout.writeln('\nChapter ${pack.chapter} "${pack.name}"');
      stdout.writeln('sheet    plates layers screws tray  diff  random-win  first/lose  hidden');
      for (final r in rows) {
        stdout.writeln(
          '${r.level.code}  ${'${r.level.panels.length}'.padLeft(5)} ${'${r.layers}'.padLeft(6)} '
          '${'${r.level.screws.length}'.padLeft(6)} ${'${r.level.trayCapacity}'.padLeft(4)} '
          '${'${r.level.difficulty ?? '-'}'.padLeft(5)}  ${_pct(r.a.randomWinProbability).padLeft(9)}  '
          '${'${r.a.firstMoves}/${r.a.trapFirstMoves}'.padLeft(9)}  ${'${r.hidden}'.padLeft(6)}',
        );
      }
    }
    String range(num Function(_Row r) f) {
      final v = [for (final r in rows) f(r)]..sort();
      return '${v.first}-${v.last} (avg ${(v.reduce((a, b) => a + b) / v.length).toStringAsFixed(1)})';
    }

    final wins = [for (final r in rows) r.a.randomWinProbability]..sort();
    summary.add(
      'ch ${pack.chapter}: plates ${range((r) => r.level.panels.length)}, layers ${range((r) => r.layers)}, '
      'screws ${range((r) => r.level.screws.length)}, tray ${range((r) => r.level.trayCapacity)}, '
      'difficulty ${range((r) => r.level.difficulty ?? 0)}, random-win median ${_pct((wins[9] + wins[10]) / 2)} '
      '(${_pct(wins.first)} to ${_pct(wins.last)}), hidden ${range((r) => r.hidden)}',
    );
  }
  stdout.writeln();
  summary.forEach(stdout.writeln);
}

String _pct(double p) => '${(p * 100).toStringAsFixed(1)}%';

final class _Row {
  _Row(this.level) : a = Solver(Board(level), capacity: level.trayCapacity).analyze();

  final Level level;
  final SolverAnalysis a;

  int get layers => {for (final p in level.panels) p.depth}.length;

  int get hidden => hiddenScrews(level);
}
