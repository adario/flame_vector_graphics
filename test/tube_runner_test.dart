// Checks the Tube Runner prototype headlessly, with flame_vector_rasterizer's
// canvas renderer and with Flame's PathComponent: the endless tube's rings and
// what they hide, that the ship flies and moves round the tube, the enemies,
// the shots and the stars, and that a new renderer's game goes on from the old
// one's.
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_vector_graphics/commons/game_story.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_climber_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_shot_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_splitter_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/endless_tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/runner_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/tube_runner_example.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/player_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/star_field_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shooter_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart'
    show
        RasterizerPolygonsComponent,
        VectorRasterizer,
        VectorRasterizerPolygons;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart' show GamepadButton;

import 'circle_drag.dart';
import 'gamepad_input.dart';
import 'pump_while_loading.dart';

void main() {
  test('only the mesh and atlas renderers add stars as the ship speeds up', () {
    final forceCanvas = VectorRasterizer.forceCanvas;
    addTearDown(() => VectorRasterizer.forceCanvas = forceCanvas);
    ({int step, int max}) starsUp(SvgRenderer renderer) =>
        TubeRunnerExample.of(renderer, ValueNotifier('')).starsUp;
    for (final renderer in [
      SvgRenderer.rasterizer,
      SvgRenderer.rasterizerAtlas,
    ]) {
      expect(starsUp(renderer), (step: 25, max: 1000));
    }
    for (final renderer in [
      SvgRenderer.rasterizerCanvas,
      SvgRenderer.flameSvg,
    ]) {
      expect(starsUp(renderer), (step: 0, max: 0));
    }
  });

  test('the rings stay square to the axis on a long flight', () {
    final tube = EndlessTube();
    for (var distance = 0.0; distance < 20000; distance += 0.37) {
      tube.advanceTo(distance);
    }
    final ring = tube.ringAt(20000);
    expect(ring.forward.dot(EndlessTube.forwardAt(20000)), closeTo(1, 1e-9));
    expect(ring.right.dot(ring.right), closeTo(1, 1e-9));
    expect(ring.right.dot(ring.forward), closeTo(0, 1e-9));
    expect(ring.down.dot(ring.right), closeTo(0, 1e-9));
  });

  test('a tube has one ring across its end, on a ring or between rings, '
      'unless the end ring is off', () {
    final view = TubeView()
      ..tube = Tubes.hexagon
      ..fit(720, 1);
    // Straight, so that nothing hides the end.
    final tube = EndlessTube(
      course: (bendFrom: 1000, bendTo: 2000, ease: ShooterMode.runEase),
    )..advanceTo(0);
    int quads(double until, {bool endRing = true}) => tube
        .quadsAt(0, view, until: until, endRing: endRing)
        .tube
        .vertexCounts
        .length;
    expect(quads(5), quads(5 - 1e-6));
    for (final until in [5.0, 5.3]) {
      expect(
        quads(until),
        quads(until, endRing: false) + Tubes.hexagon.laneCount,
      );
    }
  });

  test('a next tube that goes on has a ring across every ring spacing up to '
      'the last ring, and no far end', () {
    final next = Tubes.octagon;
    final view = TubeView()
      ..tube = Tubes.hexagon
      ..fit(720, 1);
    // Straight, so that nothing hides the next tube.
    final tube = EndlessTube(
      course: (bendFrom: 1000, bendTo: 2000, ease: ShooterMode.runEase),
    )..advanceTo(0);
    int quads({required bool goesOn}) => tube
        .quadsAt(
          0,
          view,
          until: 3,
          next: (tube: next, rim: 5),
          nextGoesOn: goesOn,
        )
        .next
        .vertexCounts
        .length;
    // Its rim and its far end.
    expect(quads(goesOn: false), next.points.length + 2 * next.laneCount);
    // From its rim to the last ring, as far ahead as the tube goes.
    const rings = EndlessTube.ahead - 5 + 1;
    expect(
      quads(goesOn: true),
      next.points.length + rings.toInt() * next.laneCount,
    );
  });

  test('a shape that flips turns round the corner onto the next lane', () {
    final tube = Tubes.hexagon;
    final view = TubeView()
      ..tube = tube
      ..fit(720, 1);
    final from = tube.bottomLane;
    final to = tube.neighbour(from, 1)!;
    final angle = tube.flipAngle(from, to);
    const at = 3.0;
    final places = (EndlessTube()..advanceTo(0))
        .quadsAt(
          0,
          view,
          marks: [
            (lane: from, at: at, flip: null, across: null),
            (lane: from, at: at, flip: (to: to, turn: 0), across: null),
            (lane: from, at: at, flip: (to: to, turn: angle), across: null),
            (lane: to, at: at, flip: null, across: null),
          ],
        )
        .places;
    expect(places, everyElement(isNotNull));
    final [still!, starting!, flipped!, landed!] = places;
    expect(starting.position, still.position);
    expect(starting.angle, still.angle);
    expect((flipped.position - landed.position).distance, lessThan(1e-6));
    expect(flipped.angle, closeTo(still.angle + angle, 1e-9));
  });

  for (final tube in [Tubes.floor, Tubes.ridge, Tubes.horseshoe]) {
    test("an open tube's nearer lanes hide what's beyond them: "
        '${tube.name}', () {
      final view = TubeView()
        ..tube = tube
        ..fit(720, 1);
      final endless = EndlessTube();
      const step = EndlessTube.step;
      var marks = 0;
      var hidden = 0;
      var wrong = 0;
      for (var distance = 0.0; distance < 2400; distance += 60) {
        endless.advanceTo(distance);
        final ship = endless.ringAt(distance);
        final eye = ship.center - ship.forward * Tube.eye;
        final first = ((distance - EndlessTube.behind) / step).floor();
        final last = ((distance + EndlessTube.ahead) / step).ceil();
        final rings = {
          for (var k = first; k <= last; k++)
            k: [
              for (final point in tube.points)
                endless.ringAt(k * step).place(point),
            ],
        };
        // A mark at the middle of each face ahead of the ship.
        final faces = [
          for (var k = (distance / step).floor() + 1; k < last; k++)
            for (var lane = 0; lane < tube.laneCount; lane++)
              (k: k, lane: lane, at: (k + 0.5) * step),
        ];
        final places = endless
            .quadsAt(
              distance,
              view,
              marks: [
                for (final face in faces)
                  (lane: face.lane, at: face.at, flip: null, across: null),
              ],
            )
            .places;
        for (final (i, face) in faces.indexed) {
          final point = endless.ringAt(face.at).place(tube.middles[face.lane]);
          var behind = false;
          for (var k = first; k < last && !behind; k++) {
            for (var lane = 0; lane < tube.laneCount && !behind; lane++) {
              if (k == face.k && lane == face.lane) {
                continue;
              }
              final after = tube.pointAfter(lane);
              behind = _hides(eye, point, [
                rings[k]![lane],
                rings[k]![after],
                rings[k + 1]![after],
                rings[k + 1]![lane],
              ]);
            }
          }
          marks++;
          if (behind) {
            hidden++;
          }
          if (behind != (places[i] == null)) {
            wrong++;
          }
        }
      }
      // Without hiding, more than a tenth of the marks would show through
      // the nearer lanes.
      expect(hidden / marks, greaterThan(0.1));
      expect(wrong / marks, lessThan(0.015));
    });
  }

  // The points inside a closed tube's cross-section lie between each lane's
  // middle and the axis.
  test("a closed tube's cross-section shows where its nearer parts don't "
      'hide it', () {
    final tube = Tubes.hexagon;
    final view = TubeView()
      ..tube = tube
      ..fit(720, 1);
    final endless = EndlessTube();
    const step = EndlessTube.step;
    var points = 0;
    var hidden = 0;
    var wrong = 0;
    for (var distance = 0.0; distance < 2400; distance += 60) {
      endless.advanceTo(distance);
      final ship = endless.ringAt(distance);
      final eye = ship.center - ship.forward * Tube.eye;
      final first = ((distance - EndlessTube.behind) / step).floor();
      final section = (distance + EndlessTube.ahead).floorToDouble();
      final last = (section / step).round();
      final rings = _ringsOf(endless, tube, first, last);
      final fill = endless.quadsAt(distance, view, section: section).section;
      final ring = endless.ringAt(section);
      for (var lane = 0; lane < tube.laneCount; lane++) {
        for (final t in [0.25, 0.5, 0.75, 0.95]) {
          final point = ring.place(tube.middles[lane] * t);
          final behind = _hiddenBy(rings, tube, first, last, eye, point);
          points++;
          if (behind) {
            hidden++;
          }
          if (behind == _inside(_worldOf(point, eye, ship, view), fill)) {
            wrong++;
          }
        }
      }
    }
    // Without hiding, more than a twentieth of the points would show
    // through the nearer parts.
    final counts = '$wrong wrong and $hidden hidden of $points';
    expect(hidden / points, greaterThan(0.05), reason: counts);
    expect(wrong / points, lessThan(0.02), reason: counts);
  });

  // The points of an open tube's section lie inside its lanes' faces, in the
  // stretch before the ring that the section comes to. Only the faces before
  // that stretch hide them: those in it are filled themselves.
  for (final (:tube, :hides) in [
    (tube: Tubes.ridge, hides: false),
    (tube: Tubes.wave, hides: true),
    (tube: Tubes.valley, hides: true),
    (tube: Tubes.horseshoe, hides: true),
  ]) {
    test("an open tube's section shows where its nearer parts don't hide "
        'it: ${tube.name}', () {
      // The Wave is flat until it morphs.
      if (tube.keyframes != null) {
        tube.morph(1);
        addTearDown(() => tube.morph(0));
      }
      final view = TubeView()
        ..tube = tube
        ..fit(720, 1);
      final endless = EndlessTube();
      const step = EndlessTube.step;
      const steps = EndlessTube.ringSpacing ~/ step;
      var points = 0;
      var hidden = 0;
      var wrong = 0;
      for (var distance = 0.0; distance < 2400; distance += 60) {
        endless.advanceTo(distance);
        final ship = endless.ringAt(distance);
        final eye = ship.center - ship.forward * Tube.eye;
        final first = ((distance - EndlessTube.behind) / step).floor();
        final section = (distance + EndlessTube.ahead).floorToDouble();
        final last = (section / step).round();
        final rings = _ringsOf(endless, tube, first, last);
        final fill = endless.quadsAt(distance, view, section: section).section;
        for (var k = last - steps; k < last; k++) {
          for (var lane = 0; lane < tube.laneCount; lane++) {
            final after = tube.pointAfter(lane);
            for (final u in [0.25, 0.5, 0.75]) {
              for (final v in [0.25, 0.75]) {
                final near = _lerp3(rings[k]![lane], rings[k]![after], u);
                final far = _lerp3(
                  rings[k + 1]![lane],
                  rings[k + 1]![after],
                  u,
                );
                final point = _lerp3(near, far, v);
                final behind = _hiddenBy(
                  rings,
                  tube,
                  first,
                  last - steps,
                  eye,
                  point,
                );
                points++;
                if (behind) {
                  hidden++;
                }
                if (behind == _inside(_worldOf(point, eye, ship, view), fill)) {
                  wrong++;
                }
              }
            }
          }
        }
      }
      // Where the tube hides some of the section, without hiding, more than
      // a twentieth of the points would show through the nearer parts.
      final counts = '$wrong wrong and $hidden hidden of $points';
      if (hides) {
        expect(hidden / points, greaterThan(0.05), reason: counts);
      }
      expect(wrong / points, lessThan(0.02), reason: counts);
    });
  }

  test('a section has nothing to fill where the tube ends before it, and an '
      "open tube's has all its lanes in the stretch before its ring", () {
    final view = TubeView()
      ..tube = Tubes.hexagon
      ..fit(720, 1);
    // Straight, so that nothing hides the section.
    final tube = EndlessTube(
      course: (bendFrom: 1000, bendTo: 2000, ease: ShooterMode.runEase),
    )..advanceTo(0);
    expect(
      tube.quadsAt(0, view, section: 5).section.vertexCounts,
      [Tubes.hexagon.points.length],
    );
    expect(
      tube.quadsAt(0, view, section: 5, until: 4).section.bounds.isEmpty,
      isTrue,
    );
    view.tube = Tubes.floor;
    final lanes = Tubes.floor.laneCount;
    const steps = EndlessTube.ringSpacing ~/ EndlessTube.step;
    expect(
      tube.quadsAt(0, view, section: 5).section.vertexCounts,
      List.filled(steps * lanes, 4),
    );
    expect(
      tube.quadsAt(0, view, section: 5, until: 4).section.bounds.isEmpty,
      isTrue,
    );
  });

  for (final tube in [Tubes.hexagon, Tubes.wave]) {
    test('the nearest ring whose section the tube hides wholly is found: '
        '${tube.name}', () {
      // The Wave is flat until it morphs.
      if (tube.keyframes != null) {
        tube.morph(1);
        addTearDown(() => tube.morph(0));
      }
      final view = TubeView()
        ..tube = tube
        ..fit(720, 1);
      final endless = EndlessTube();
      const spacing = EndlessTube.ringSpacing;
      bool shows(double distance, double ring) => !endless
          .quadsAt(distance, view, section: ring)
          .section
          .bounds
          .isEmpty;
      var found = 0;
      for (var distance = 0.0; distance < 2400; distance += 60) {
        endless.advanceTo(distance);
        final hidden = endless
            .quadsAt(distance, view, findsHidden: true)
            .hidden;
        final far = ((distance + EndlessTube.ahead) / spacing).floor();
        final until = hidden == null ? far : (hidden / spacing).round() - 1;
        for (
          var ring = (distance / spacing).floor() + 1;
          ring <= until;
          ring++
        ) {
          expect(shows(distance, ring * spacing), isTrue, reason: '$ring');
        }
        if (hidden != null) {
          found++;
          expect(hidden, greaterThan(distance));
          expect(shows(distance, hidden), isFalse, reason: '$hidden');
        }
      }
      // The tube bends enough to hide some rings wholly.
      expect(found, greaterThan(0));
    });
  }

  testWidgets('one section at a time comes from a ring out of sight to past '
      'the ship, filled over the world in a closed tube', (tester) async {
    const renderer = SvgRenderer.rasterizerCanvas;
    await tester.pumpWidget(
      MaterialApp(
        home: GameStory<TubeRunnerExample, Object>(
          renderer: renderer,
          create: (status, _) =>
              TubeRunnerExample.of(renderer, status, random: math.Random(1)),
        ),
      ),
    );
    final game = tester
        .widget<GameWidget<TubeRunnerExample>>(
          find.byWidgetPredicate((w) => w is GameWidget),
        )
        .game!;
    await pumpWhileLoading(tester, () => !game.isLoaded);
    final runner = game.runner..spawning = false;
    final first = runner.sectionAt!;
    expect(first, greaterThan(runner.flown));
    expect(runner.tube.isOpen, isFalse);
    final camera = game.camera;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    // Where the tube bends, the section can lie wholly behind the bend at
    // first, with nothing to fill: it shows before it reaches the ship.
    var filled = false;
    var filledPast = false;
    for (var i = 0; i < 400 && runner.sectionAt == first; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (runner.sectionFill case final fill?
          when camera.viewport.descendants().contains(fill)) {
        filled = true;
        filledPast = filledPast || runner.flown > first;
        expect(game.world.descendants().contains(fill), isFalse);
        expect(
          camera.backdrop
              .descendants()
              .whereType<RasterizerPolygonsComponent>(),
          isEmpty,
        );
      }
    }
    expect(filled, isTrue);
    expect(filledPast, isTrue);
    expect(
      runner.flown,
      greaterThanOrEqualTo(first + RunnerMode.sectionPast),
    );
    expect(runner.sectionAt, greaterThan(runner.flown));
  });

  testWidgets('sparks fly from the section as a shot crosses it, then go', (
    tester,
  ) async {
    const renderer = SvgRenderer.rasterizerCanvas;
    await tester.pumpWidget(
      MaterialApp(
        home: GameStory<TubeRunnerExample, Object>(
          renderer: renderer,
          create: (status, _) =>
              TubeRunnerExample.of(renderer, status, random: math.Random(1)),
        ),
      ),
    );
    final game = tester
        .widget<GameWidget<TubeRunnerExample>>(
          find.byWidgetPredicate((w) => w is GameWidget),
        )
        .game!;
    await pumpWhileLoading(tester, () => !game.isLoaded);
    final runner = game.runner..spawning = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    const frame = Duration(milliseconds: 16);
    await tester.pump(frame);
    expect(runner.sparks, isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 1000 && runner.sparks.isEmpty; i++) {
      await tester.pump(frame);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    final sparks = runner.sparks.first;
    // In the colour of the first tube, as the section's fill is.
    expect(sparks.color, TubeColors.tube);
    expect(sparks.startColor, TubeColors.tube);
    expect(sparks.towardShip, isTrue);
    expect(sparks.mark.at, runner.sectionAt);
    expect(sparks.mark.lane, runner.ship.lane);
    // The shots already on their way cross it first.
    for (var i = 0; i < 200 && runner.sparks.isNotEmpty; i++) {
      await tester.pump(frame);
    }
    expect(runner.sparks, isEmpty);
    await tester.pump(frame);
    expect(sparks.isMounted, isFalse);
  });

  for (final renderer in [SvgRenderer.rasterizerCanvas, SvgRenderer.flameSvg]) {
    testWidgets('the ship flies and moves with ${renderer.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) =>
                TubeRunnerExample.of(renderer, status, random: math.Random(1)),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      final lane = game.runner.ship.lane;
      // A key starts the game at READY.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(game.runner.state, RunnerState.play);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        game.runner.flown,
        closeTo(61 * 0.016 * TubeHost.defaultFlightSpeed, 0.05),
      );
      expect(game.runner.ship.lane, isNot(lane));
      expect(game.exampleStats.first, isNot('0 quads'));
    });

    testWidgets('a shot destroys a seeder, and cuts its spike back, with '
        '${renderer.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) =>
                TubeRunnerExample.of(renderer, status, random: math.Random(1)),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 400 && game.runner.seeders.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final seeder = game.runner.seeders.single;
      game.runner.ship.moveBy(
        (seeder.spike.lane - game.runner.ship.lane).toDouble(),
      );
      expect(game.runner.ship.lane, seeder.spike.lane);
      // Fires until the seeder is gone, and then at its spike.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 300 && game.score <= EnemyKind.seeder.score; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(game.runner.seeders, isNot(contains(seeder)));
      expect(game.score, EnemyKind.seeder.score + ShooterMode.spikeScore);
      expect(game.runner.state, RunnerState.play);
    });

    testWidgets('a shot destroys a climber, with ${renderer.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) =>
                TubeRunnerExample.of(renderer, status, random: math.Random(1)),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      game.runner.addEnemy(EnemyKind.climber, game.runner.ship.lane);
      final climber = game.runner.enemies.single;
      // Fires, following the climber as it flips, until it's gone, before
      // the first seeder comes.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 1000 && game.score < EnemyKind.climber.score; i++) {
        game.runner.ship.moveBy(
          (climber.currentLane - game.runner.ship.lane).toDouble(),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(game.runner.enemies, isNot(contains(climber)));
      expect(game.score, EnemyKind.climber.score);
      expect(game.runner.state, RunnerState.play);
    });

    testWidgets("a zapper's bolt destroys the ship in its lane, with "
        '${renderer.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) =>
                TubeRunnerExample.of(renderer, status, random: math.Random(1)),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      final lane = game.tube.neighbour(game.runner.ship.lane, 2)!;
      game.runner.addEnemy(EnemyKind.zapper, lane);
      // The first pulse comes 2.4 seconds in, before the zapper's first flip
      // at 3 seconds or later, and strikes TubeHost.boltGrace into it. It
      // leaves the ship in another lane alone.
      for (var i = 0; i < 300 && !game.runner.isStriking; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.runner.isStriking, isTrue);
      expect(game.runner.state, RunnerState.play);
      game.runner.ship.moveBy(2);
      expect(game.runner.ship.lane, lane);
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.runner.state, RunnerState.dying);
      expect(game.lives, TubeHost.startLives - 1);
    });

    testWidgets('a splitter splits near the ship, or when shot, with '
        '${renderer.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) =>
                TubeRunnerExample.of(renderer, status, random: math.Random(1)),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      // A splitter two lanes from the ship, unshot, splits 4 tube units ahead
      // of the ship into climbers that flip onto the lanes on either side.
      final lane = game.tube.neighbour(game.runner.ship.lane, 2)!;
      game.runner.addEnemy(EnemyKind.splitter, lane);
      bool splitting() =>
          game.runner.enemies.whereType<RunnerSplitterComponent>().isNotEmpty;
      for (var i = 0; i < 1000 && splitting(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final climbers = game.runner.enemies.whereType<RunnerClimberComponent>();
      expect(climbers, hasLength(2));
      expect(climbers.map((climber) => climber.mark.flip?.to).toSet(), {
        game.tube.neighbour(lane, -1),
        game.tube.neighbour(lane, 1),
      });
      expect(
        climbers.first.at - game.runner.flown,
        closeTo(RunnerSplitterComponent.splitAhead, 0.1),
      );
      expect(game.score, 0);
      // A shot splitter scores, and splits too.
      game.runner.addEnemy(EnemyKind.splitter, game.runner.ship.lane);
      final splitter = game.runner.enemies.last;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 1000 && game.score < EnemyKind.splitter.score; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(game.runner.enemies, isNot(contains(splitter)));
      expect(game.score, greaterThanOrEqualTo(EnemyKind.splitter.score));
      expect(game.runner.state, RunnerState.play);
    });

    testWidgets('round an open tube, the ship stops at its ends, and a '
        'splitter at an end splits into a climber that stays, with '
        '${renderer.name}', (tester) async {
      final tube = Tubes.floor;
      await tester.pumpWidget(
        MaterialApp(
          home: GameStory<TubeRunnerExample, Object>(
            renderer: renderer,
            create: (status, _) => TubeRunnerExample.of(
              renderer,
              status,
              random: math.Random(1),
              tube: tube,
            ),
          ),
        ),
      );
      final game = tester
          .widget<GameWidget<TubeRunnerExample>>(
            find.byWidgetPredicate((w) => w is GameWidget),
          )
          .game!;
      await pumpWhileLoading(tester, () => !game.isLoaded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      game.runner.ship.moveBy(-2.0 * tube.laneCount);
      expect(game.runner.ship.lane, 0);
      game.runner.ship.moveBy(2.0 * tube.laneCount);
      expect(game.runner.ship.lane, tube.laneCount - 1);
      game.runner.addEnemy(EnemyKind.splitter, 0);
      bool splitting() =>
          game.runner.enemies.whereType<RunnerSplitterComponent>().isNotEmpty;
      for (var i = 0; i < 1000 && splitting(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final climbers = game.runner.enemies.whereType<RunnerClimberComponent>();
      expect(climbers, hasLength(2));
      expect(climbers.map((climber) => climber.mark.flip?.to).toSet(), {
        null,
        1,
      });
      expect(climbers.map((climber) => climber.lane), everyElement(0));
      expect(game.runner.state, RunnerState.play);
    });
  }

  _snapshotTests();
  _starsTests();
  _lapTests();

  testWidgets('a gamepad begins the game at READY with a button, aims the '
      'ship with its left stick, and fires with A', (tester) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.runner.state, RunnerState.ready);
    padPress(game, GamepadButton.b);
    expect(game.runner.state, RunnerState.play);
    padRelease(game, GamepadButton.b);
    final tube = game.view.tube;
    final steps = tube.laneCount * PlayerComponent.stepsPerLane;
    final target = (game.shipStep + steps ~/ 4) % steps;
    padStickAt(game, target);
    for (var i = 0; i < 60 && game.shipStep != target; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.shipStep, target);
    padPress(game, GamepadButton.a);
    expect(game.isFiring, isTrue);
    padRelease(game, GamepadButton.a);
    expect(game.isFiring, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("on a phone, the ship follows a finger round the tube's near "
      'end', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    // A frame mounts the game's drag dispatcher.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(game.runner.state, RunnerState.play);
    final ship = game.runner.ship;
    double shipAngle() => math.atan2(ship.position.y, ship.position.x);
    final from = shipAngle();
    await drawCircle(
      tester,
      nearEndCentreOf(tester, game),
      from: from,
      turns: 0.25,
    );
    expect(turnOf(shipAngle() - from - math.pi / 2), closeTo(0, 0.05));
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  for (final tube in [Tubes.hexagon, Tubes.floor]) {
    test('on the ${tube.name}, the eye sees down a lane as far as a shape '
        'there shows', () {
      final view = TubeView()
        ..tube = tube
        ..fit(720, 1);
      final endless = EndlessTube();
      var hidden = 0;
      for (var distance = 0.0; distance < 2400; distance += 30) {
        endless.advanceTo(distance);
        for (var lane = 0; lane < tube.laneCount; lane++) {
          final sight = endless.sightAlong(lane, distance, view);
          if (sight >= distance + EndlessTube.ahead - EndlessTube.step) {
            continue;
          }
          hidden++;
          final places = endless
              .quadsAt(
                distance,
                view,
                marks: [
                  (lane: lane, at: sight, flip: null, across: null),
                  (
                    lane: lane,
                    at: sight + EndlessTube.step / 4,
                    flip: null,
                    across: null,
                  ),
                ],
              )
              .places;
          expect(places.first, isNotNull, reason: 'at $distance, $lane');
          expect(places.last, isNull, reason: 'at $distance, $lane');
        }
      }
      // The tube's bends hide some lanes' far ends.
      expect(hidden, greaterThan(10));
    });
  }

  /// Flies [game]'s ship with no enemies until the tube bends its lane out
  /// of sight nearer than [RunnerShotComponent.range] ahead, and returns how
  /// far along the axis the eye sees down the lane.
  Future<double> flyToBend(WidgetTester tester, TubeRunnerExample game) async {
    final runner = game.runner..spawning = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 5000; i++) {
      final sight = runner.endlessTube.sightAlong(
        runner.ship.lane,
        runner.flown,
        runner.view,
      );
      if (sight < runner.flown + RunnerShotComponent.range - 2) {
        return sight;
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    fail('No bend hides the lane');
  }

  testWidgets('an enemy comes where it shows as its flash ends', (
    tester,
  ) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    await flyToBend(tester, game);
    final runner = game.runner
      ..addEnemy(EnemyKind.seeder, game.runner.ship.lane);
    final seeder = runner.enemies.single;
    // Nearer than the farthest ring, beyond the bend.
    expect(
      seeder.at,
      lessThan(runner.flown + EndlessTube.ahead - EndlessTube.ringSpacing),
    );
    var shown = double.nan;
    while (seeder.flash > 0) {
      await tester.pump(const Duration(milliseconds: 16));
      if (seeder.isVisible && shown.isNaN) {
        shown = seeder.flash * RunnerEnemyComponent.flashTime;
      }
    }
    expect(seeder.isVisible, isTrue);
    // Within half a second of the flash's end.
    expect(shown, lessThan(0.5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ship speeds up no more once it would fly past the '
      'farthest ring over a flash, and enemies still come', (tester) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    final runner = game.runner..spawning = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    // Far more kills than it takes, from the top flight speed, to fly past
    // the last ring over a flash.
    for (var i = 0; i < 200; i++) {
      runner
        ..addEnemy(EnemyKind.climber, 0)
        ..destroyEnemy(runner.enemies.single);
    }
    expect(
      runner.speed * RunnerEnemyComponent.flashTime,
      EndlessTube.ahead - EndlessTube.ringSpacing,
    );
    runner.addEnemy(EnemyKind.climber, 0);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a shot goes once the tube bends it out of sight, and hits '
      "nothing that doesn't show", (tester) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    await flyToBend(tester, game);
    final runner = game.runner
      ..addEnemy(EnemyKind.climber, game.runner.ship.lane);
    final climber = runner.enemies.single as RunnerFlipperComponent;
    // Keeps it just out of sight, within a shot's range, while the ship
    // fires down its lane.
    void hide() {
      final sight = runner.endlessTube.sightAlong(
        climber.currentLane,
        runner.flown,
        runner.view,
      );
      climber.at = math.min(
        sight + EndlessTube.step,
        runner.flown + RunnerShotComponent.range - EndlessTube.step,
      );
      runner.ship.moveBy((climber.currentLane - runner.ship.lane).toDouble());
    }

    hide();
    await tester.pump(const Duration(milliseconds: 16));
    expect(climber.isVisible, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 90; i++) {
      hide();
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(runner.enemies, contains(climber));
    expect(game.score, 0);
    // Once it climbs into sight, a shot destroys it.
    for (var i = 0; i < 1000 && runner.enemies.contains(climber); i++) {
      runner.ship.moveBy((climber.currentLane - runner.ship.lane).toDouble());
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(runner.enemies, isNot(contains(climber)));
    expect(game.score, EnemyKind.climber.score);
    await tester.pumpWidget(const SizedBox());
  });
}

/// Returns where each point of [tube]'s outline lies in 3D, round each ring
/// of [endless] from index [first] to [last], by index.
Map<int, List<Point3>> _ringsOf(
  EndlessTube endless,
  Tube tube,
  int first,
  int last,
) => {
  for (var k = first; k <= last; k++)
    k: [
      for (final point in tube.points)
        endless.ringAt(k * EndlessTube.step).place(point),
    ],
};

/// Returns whether a face of [tube] between the [rings] from index [first]
/// to [until] hides [point] from [eye].
bool _hiddenBy(
  Map<int, List<Point3>> rings,
  Tube tube,
  int first,
  int until,
  Point3 eye,
  Point3 point,
) {
  for (var k = first; k < until; k++) {
    for (var face = 0; face < tube.laneCount; face++) {
      final after = tube.pointAfter(face);
      if (_hides(eye, point, [
        rings[k]![face],
        rings[k]![after],
        rings[k + 1]![after],
        rings[k + 1]![face],
      ])) {
        return true;
      }
    }
  }
  return false;
}

/// Returns where [point] lands in [view]'s world, seen from [eye] behind
/// the [ship]'s ring, moved right and down as the tube's lines are.
Offset _worldOf(Point3 point, Point3 eye, Ring ship, TubeView view) {
  final offset = point - eye;
  final z = offset.dot(ship.forward);
  final shift = view.devicePixel / 16;
  return Offset(
    offset.dot(ship.right) / z * view.scaleOf(1) + shift,
    offset.dot(ship.down) / z * view.scaleOf(1) + shift,
  );
}

/// Returns the point [t] of the way from [a] to [b].
Point3 _lerp3(Point3 a, Point3 b, double t) => a + (b - a) * t;

/// Returns whether [point] lies inside any of [polygons].
bool _inside(Offset point, VectorRasterizerPolygons polygons) {
  final vertices = polygons.vertices;
  var offset = 0;
  for (final count in polygons.vertexCounts) {
    Offset at(int i) =>
        Offset(vertices[offset + 2 * i], vertices[offset + 2 * i + 1]);
    var inside = false;
    for (var i = 0, j = count - 1; i < count; j = i++) {
      final a = at(i);
      final b = at(j);
      if ((a.dy > point.dy) != (b.dy > point.dy) &&
          point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    if (inside) {
      return true;
    }
    offset += 2 * count;
  }
  return false;
}

/// Returns whether the quad of [corners] hides [point] from [eye]: whether
/// one of its two triangles crosses the line of sight between them, by the
/// Möller-Trumbore algorithm.
bool _hides(Point3 eye, Point3 point, List<Point3> corners) {
  final sight = point - eye;
  for (final [a, b, c] in [
    [corners[0], corners[1], corners[2]],
    [corners[0], corners[2], corners[3]],
  ]) {
    final ab = b - a;
    final ac = c - a;
    final p = sight.cross(ac);
    final determinant = ab.dot(p);
    if (determinant.abs() < 1e-12) {
      continue;
    }
    final fromA = eye - a;
    final u = fromA.dot(p) / determinant;
    final q = fromA.cross(ab);
    final v = sight.dot(q) / determinant;
    final t = ac.dot(q) / determinant;
    // Only a crossing short of the point counts, as the point lies on a face
    // itself.
    if (u >= 0 && v >= 0 && u + v <= 1 && t > 1e-6 && t < 1 - 1e-3) {
      return true;
    }
  }
  return false;
}

/// Returns the story of a Tube Runner game for [renderer], at [speed].
///
/// Each new game goes on from the snapshot of the game before.
Widget _story(SvgRenderer renderer, {double speed = 1}) => MaterialApp(
  home: GameStory<TubeRunnerExample, TubeRunnerSnapshot>(
    renderer: renderer,
    create: (status, from) => TubeRunnerExample.of(
      renderer,
      status,
      random: math.Random(1),
      from: from,
    ),
    snapshot: (game) => game.snapshot,
    speed: speed,
  ),
);

/// Returns the story's game, once loaded.
Future<TubeRunnerExample> _gameOf(WidgetTester tester) async {
  final game = tester
      .widget<GameWidget<TubeRunnerExample>>(
        find.byWidgetPredicate((w) => w is GameWidget),
      )
      .game!;
  await pumpWhileLoading(tester, () => !game.isLoaded);
  return game;
}

/// Checks that the stars come as fast as the ship flies, and turn toward
/// the tube's bends, and that the Stars knob changes how many there are.
void _starsTests() {
  testWidgets('the stars come as much closer as the ship flies, faster for '
      "each enemy it destroys, and turn toward the tube's bends ahead, not "
      'with the ship', (tester) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    final runner = game.runner..spawning = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(runner.state, RunnerState.play);
    runner
      ..addEnemy(EnemyKind.climber, 0)
      ..destroyEnemy(runner.enemies.single);
    expect(runner.speed, greaterThan(TubeHost.defaultFlightSpeed));
    // The first frame after the key flies nothing.
    await tester.pump(const Duration(milliseconds: 16));
    double wrapped(double angle) =>
        angle - 2 * math.pi * (angle / (2 * math.pi)).roundToDouble();
    // A star that stays on screen, which turns as much as the bend says,
    // nearer ones more, and comes as much closer as the ship flies.
    Future<double> frame() async {
      const from = Offset(1.5, 0.5);
      final star = runner.stars.stars.first
        ..point = from
        ..eyeDistance = 6;
      final flown = runner.flown;
      await tester.pump(const Duration(milliseconds: 16));
      final closer = runner.flown - flown;
      expect(closer, closeTo(runner.speed * 0.016, 1e-9));
      expect(star.eyeDistance, closeTo(6 - closer, 1e-9));
      final turn = wrapped(star.point.direction - from.direction);
      final ratio =
          StarFieldComponent.turnRatio *
          StarFieldComponent.bright /
          star.eyeDistance;
      final bend = runner.endlessTube.bendAt(
        runner.flown,
        StarFieldComponent.bendAhead,
      );
      expect(
        turn,
        closeTo(StarFieldComponent.bendTurn * bend * closer * ratio, 1e-9),
      );
      expect(star.point.distance, closeTo(from.distance, 1e-9));
      return bend;
    }

    final bends = <double>[];
    for (var i = 0; i < 30; i++) {
      // The ship's moves don't turn them.
      runner.moveShipBy(i.isEven ? 1 : -1);
      bends.add(await frame());
    }
    // The tube bends there, so the stars do turn.
    expect(bends.map((bend) => bend.abs()), everyElement(greaterThan(0.05)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Stars knob changes how many stars there are in the '
      'running game, even in a still world', (tester) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    final field = game.runner.stars;
    expect(field.stars, hasLength(TubeHost.defaultStarCount));
    expect(field.children, hasLength(TubeHost.defaultStarCount));
    // The last ones go.
    final first = field.stars.first;
    game.starCount = 20;
    // Flame adds and removes the children over the next frames, once what
    // loads before them has loaded.
    await pumpWhileLoading(
      tester,
      () => field.children.length != game.starCount,
    );
    expect(field.stars, hasLength(20));
    expect(field.stars.first, same(first));
    expect(field.children, hasLength(20));
    game.starCount = 0;
    await pumpWhileLoading(
      tester,
      () => field.children.length != game.starCount,
    );
    expect(field.stars, isEmpty);
    expect(field.children, isEmpty);
    // In a still world, new ones come at once, at random distances.
    game.world.timeScale = 0;
    game.starCount = 1000;
    await pumpWhileLoading(
      tester,
      () => field.children.length != game.starCount,
    );
    expect(field.stars, hasLength(1000));
    expect(field.children, hasLength(1000));
    final distances = field.stars.map((star) => star.eyeDistance).toSet();
    expect(distances.length, greaterThan(900));
    expect(
      distances,
      everyElement(inInclusiveRange(TubeView.near, StarFieldComponent.far)),
    );
    await tester.pumpWidget(const SizedBox());
  });
}

/// Checks that a lap ends once its time is up, and the next tube takes over.
void _lapTests() {
  testWidgets('a lap ends as its time runs out: the tube straightens out and '
      'ends where the ship is then, no enemy comes past its end, and within '
      '3 seconds the ship glides onto the next tube, which takes over at its '
      'rim with a longer lap, even with a new renderer on the way', (
    tester,
  ) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    var game = await _gameOf(tester);
    var runner = game.runner..spawning = false;
    final tubes = TubeRunnerExample.tubes;
    final first = game.tube;
    final next = tubes[(tubes.indexOf(first) + 1) % tubes.length];
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.roundText.text, 'LAP 0:45');
    const frame = Duration(milliseconds: 100);
    Future<void> pumpUntil(bool Function() done) async {
      for (var i = 0; i < 2000 && !done(); i++) {
        await tester.pump(frame);
      }
      expect(done(), isTrue);
    }

    // The lap's end is set where the ship will be when the lap's time is up,
    // once that's no farther ahead than the lead.
    await pumpUntil(() => runner.isEndingLap);
    final end = runner.lapEnd!;
    final ahead =
        (TubeRunnerExample.firstLapTime - runner.tubeTime) * runner.speed;
    expect(
      ahead,
      inInclusiveRange(
        RunnerMode.lapLead - runner.speed * 0.1,
        RunnerMode.lapLead,
      ),
    );
    expect(end.exit, closeTo(runner.flown + ahead, 1e-9));
    expect(end.tube, next);
    expect(runner.endlessTube.course!.bendTo, end.exit);
    final course = runner.endlessTube.course;

    // A new renderer goes on with the lap's end.
    await tester.pumpWidget(_story(SvgRenderer.flameSvg, speed: 0));
    game = await _gameOf(tester);
    runner = game.runner..spawning = false;
    final reported = <Tube>[];
    game.onTube = reported.add;
    expect(runner.lapEnd, end);
    expect(runner.endlessTube.course, course);
    await tester.pumpWidget(_story(SvgRenderer.flameSvg));

    // Once the farthest ring is past the tube's end, no enemy comes.
    await pumpUntil(
      () =>
          runner.flown + EndlessTube.ahead > end.exit + EndlessTube.ringSpacing,
    );
    runner.spawning = true;
    // The ship gets to the tube's end as the lap's time runs out, where the
    // tube goes straight.
    await pumpUntil(() => runner.flown >= end.exit);
    expect(runner.tubeTime, closeTo(TubeRunnerExample.firstLapTime, 0.15));
    expect(game.roundText.text, 'LAP 0:00');
    expect(runner.enemies, isEmpty);
    expect(
      runner.endlessTube.bendAt(runner.flown, EndlessTube.ahead),
      closeTo(0, 1e-9),
    );
    // The ship glides onto the next tube across the gap.
    var seconds = 0.0;
    var glided = false;
    while (game.tube == first && seconds < 10) {
      final glide = runner.ship.glide;
      glided |= runner.ship.glideTube == next && glide > 0 && glide < 1;
      await tester.pump(frame);
      seconds += 0.1;
    }
    expect(seconds, lessThanOrEqualTo(3));
    expect(glided, isTrue);
    // The next tube takes over, with a longer lap.
    expect(game.tube, next);
    expect(reported, [next]);
    expect(runner.isEndingLap, isFalse);
    expect(runner.ship.glideTube, isNull);
    expect(runner.tubeTime, lessThan(0.1));
    expect(game.snapshot.laps, 1);
    expect(game.lapTime, TubeRunnerExample.lapTimes[1]);
    await tester.pump(frame);
    expect(game.roundText.text, 'LAP 1:00');
    // It goes on straight, as far ahead as it showed as the next tube.
    expect(
      runner.endlessTube.bendAt(runner.flown, EndlessTube.ahead),
      closeTo(0, 1e-9),
    );
    await tester.pumpWidget(const SizedBox());
  });
}

/// Checks that a new renderer's game goes on from the old one's.
void _snapshotTests() {
  testWidgets('a new renderer goes on from the same distance, score, lives, '
      'ship, enemies, spikes and shots, where they show, and from Game Over', (
    tester,
  ) async {
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final game = await _gameOf(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    final runner = game.runner;
    final lane = runner.ship.lane;
    final laneCount = game.view.tube.laneCount;
    for (final (i, kind) in [
      EnemyKind.seeder,
      EnemyKind.climber,
      EnemyKind.zapper,
      EnemyKind.splitter,
    ].indexed) {
      runner.addEnemy(kind, (lane + 1 + i) % laneCount);
    }
    // The ship fires down its lane as it flies, and the enemies climb.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 180; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game
      ..score = 1234
      ..lives = 2;
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas, speed: 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(runner.state, RunnerState.play);
    final snapshot = game.snapshot;
    expect(snapshot.runner.shots, isNotEmpty);
    expect(snapshot.runner.spikes, isNotEmpty);
    expect(snapshot.runner.enemies, isNotEmpty);
    // A hidden shape keeps the place where it last showed, so only the shown
    // shapes' places count.
    List<Offset?> placesOf(RunnerMode runner) => [
      for (final shape in <PositionComponent>[
        runner.ship,
        ...runner.enemies,
        ...runner.children.whereType<RunnerShotComponent>(),
      ])
        if ((shape as HasVisibility).isVisible)
          shape.position.toOffset()
        else
          null,
    ];
    final places = placesOf(runner);

    await tester.pumpWidget(_story(SvgRenderer.flameSvg, speed: 0));
    final next = await _gameOf(tester);
    expect(next, isNot(same(game)));
    await tester.pump(const Duration(milliseconds: 16));
    final again = next.snapshot;
    // Records compare their lists by identity, so the lists are compared on
    // their own.
    expect((again.score, again.lives), (1234, 2));
    expect(again.runner.spikes, snapshot.runner.spikes);
    expect(again.runner.enemies, snapshot.runner.enemies);
    expect(again.runner.shots, snapshot.runner.shots);
    expect(again.runner.ship, snapshot.runner.ship);
    expect(
      (again.runner.state, again.runner.flown, again.runner.tubeTime),
      (snapshot.runner.state, snapshot.runner.flown, snapshot.runner.tubeTime),
    );
    final placesAgain = placesOf(next.runner);
    expect(placesAgain, hasLength(places.length));
    expect(places.nonNulls, hasLength(greaterThan(1)));
    for (final (i, place) in placesAgain.indexed) {
      expect(place == null, places[i] == null);
      if (place != null) {
        expect((place - places[i]!).distance, lessThan(1e-9));
      }
    }

    // The game goes on, until a seeder down the ship's lane ends it.
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(_story(SvgRenderer.flameSvg));
    next.lives = 1;
    next.runner.addEnemy(EnemyKind.seeder, next.runner.ship.lane);
    for (var i = 0; i < 1000 && !next.runner.isOver; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(next.runner.isOver, isTrue);

    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas));
    final over = await _gameOf(tester);
    await tester.pump(const Duration(milliseconds: 16));
    expect(over.runner.isOver, isTrue);
    expect(over.gameOverText.isMounted, isTrue);
    expect(over.runner.ship.isVisible, isFalse);
    // The ship flies on, and the Speed knob still sets the world's pace.
    expect(over.world.timeScale, 1);
    final flown = over.runner.flown;
    await tester.pump(const Duration(milliseconds: 16));
    expect(over.runner.flown, greaterThan(flown));
    await tester.pumpWidget(_story(SvgRenderer.rasterizerCanvas, speed: 0.5));
    expect(over.world.timeScale, 0.5);
    // Enter starts a new game, at READY.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 16));
    expect(over.runner.isReady, isTrue);
    expect(over.lives, TubeHost.startLives);
    expect(over.world.timeScale, 0.5);
    await tester.pumpWidget(const SizedBox());
  });
}
