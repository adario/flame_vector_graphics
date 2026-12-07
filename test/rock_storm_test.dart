import 'dart:math' as math;

import 'package:flame/components.dart' show Vector2;
import 'package:flame_vector_graphics/commons/game_story.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/castle_component.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/storm_bodies.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_level.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_shapes.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_while_loading.dart';

/// Pumps the game with [renderer], from [firstLevel], and waits for it to
/// load.
Future<RockStormExample> pumpGame(
  WidgetTester tester, {
  SvgRenderer renderer = SvgRenderer.rasterizer,
  int firstLevel = 0,
}) async {
  late RockStormExample game;
  await tester.pumpWidget(
    MaterialApp(
      home: GameStory<RockStormExample, Never>(
        renderer: renderer,
        create: (status, _) => game = RockStormExample.of(
          renderer,
          status,
          random: math.Random(1),
          firstLevel: firstLevel,
        ),
      ),
    ),
  );
  // Box2D loads outside the test's fake time.
  await pumpWhileLoading(tester, () => !game.isLoaded);
  expect(game.isLoaded, isTrue);
  await pumpFrames(tester, 5);
  return game;
}

Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  // Tests run without Impeller, so flame_vector_rasterizer draws with
  // vector_rasterizer's canvas renderer.
  for (final renderer in [SvgRenderer.flameSvg, SvgRenderer.rasterizer]) {
    testWidgets('a key starts wave 1 with ${renderer.label}, and it plays', (
      tester,
    ) async {
      final game = await pumpGame(tester, renderer: renderer);
      expect(game.state, StormState.ready);
      expect(game.rocks, isEmpty);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
      await pumpFrames(tester, 2);
      expect(game.state, StormState.playing);
      expect(game.wave, 1);
      expect(game.rocks, hasLength(game.level.rocks));
      // Fire for a while.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await pumpFrames(tester, 30);
      expect(
        game.world.children.whereType<ShotComponent>(),
        isNotEmpty,
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await pumpFrames(tester, 120);
    });
  }

  testWidgets('a hit rock splits in two smaller ones, and shatters last', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    final rock = game.rocks.first;
    final count = game.rocks.length;
    game.destroyRock(rock, push: Vector2(10, 0));
    await pumpFrames(tester, 2);
    expect(game.rocks, hasLength(count + 1));
    expect(game.score, RockSize.large.score);
    expect(
      game.shards,
      hasLength(StormShapes.rocks[RockSize.large]!.first.edges.length),
    );
    final small = game.rocks.where((r) => r.size == RockSize.medium).first;
    game.destroyRock(small, push: Vector2(10, 0));
    await pumpFrames(tester, 2);
    final smallest = game.rocks.firstWhere((r) => r.size == RockSize.small);
    final before = game.rocks.length;
    game.destroyRock(smallest, push: Vector2(10, 0));
    await pumpFrames(tester, 2);
    expect(game.rocks, hasLength(before - 1));
  });

  testWidgets('only shots score, and points bring no extra life', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    final bumper = game.world.children.whereType<BumperComponent>().first;
    game.bump(game.rocks.first, bumper);
    expect(game.score, 0);
    game.destroyRock(game.rocks.first, push: Vector2(10, 0), multiplier: 1000);
    expect(game.score, 1000 * RockSize.large.score);
    expect(game.lives, RockStormExample.startLives);
  });

  testWidgets('a rock takes its size in hits off a ring segment', (
    tester,
  ) async {
    // At READY, no rocks hit the ring.
    final game = await pumpGame(tester);
    final ring = game.ring;
    final shapes = ring.body.shapes;
    const speed = RingComponent.hardHit;
    final segments = ring.segmentsLeft;
    expect(
      ring.hit(shapes[0], speed - 0.1, RockSize.large.damage),
      RingHit.none,
    );
    expect(
      ring.hit(shapes[0], speed, RockSize.large.damage),
      RingHit.damaged,
    );
    // A hit right after another one does nothing.
    expect(ring.hit(shapes[0], speed, RockSize.small.damage), RingHit.none);
    await pumpFrames(tester, 8);
    expect(
      ring.hit(shapes[0], speed, RockSize.small.damage),
      RingHit.destroyed,
    );
    expect(ring.segmentsLeft, segments - 1);
  });

  testWidgets('a hit on a wall flashes only that wall', (tester) async {
    // At READY, no rocks hit the walls.
    final game = await pumpGame(tester);
    final arena = game.world.children.whereType<ArenaComponent>().single;
    final flashes = arena.children.whereType<FlashComponent>().toList();
    expect(flashes, hasLength(arena.body.shapes.length));
    // Each flash lies along its wall, straight ones included.
    final points = arena.points;
    for (final (i, flash) in flashes.indexed) {
      final middle = (points[i] + points[(i + 1) % points.length]) / 2;
      final drawn = flash.lines.first.drawing.absoluteCenter;
      expect(drawn.distanceTo(middle), lessThan(1e-3));
    }
    // Box2D lists a body's shapes newest first, so the wall's shape is the one
    // with its index.
    arena.glowFlash(
      arena.body.shapes.firstWhere((shape) => shape.userData == 2),
    );
    expect(
      [for (final flash in flashes) flash.lit],
      [
        for (var i = 0; i < flashes.length; i++) i == 2,
      ],
    );
  });

  test('each level fills the arena, with its bumpers inside it', () {
    for (final level in levels) {
      for (final square in [false, true]) {
        final outline = level.outline(square: square);
        final reason = '${level.name}, square: $square';
        final xs = [for (final point in outline) point.dx];
        final ys = [for (final point in outline) point.dy];
        expect(xs.reduce(math.min), closeTo(-1, 1e-9), reason: reason);
        expect(xs.reduce(math.max), closeTo(1, 1e-9), reason: reason);
        expect(ys.reduce(math.min), closeTo(-1, 1e-9), reason: reason);
        expect(ys.reduce(math.max), closeTo(1, 1e-9), reason: reason);
        for (final bumper in level.bumpers) {
          expect(_inside(bumper, outline), isTrue, reason: reason);
        }
      }
    }
  });

  testWidgets('a square arena makes the octagon regular', (tester) async {
    final game = await pumpGame(tester);
    expect(game.level.name, 'OCTAGON');
    List<double> sides() {
      final points = game.world.children
          .whereType<ArenaComponent>()
          .single
          .points;
      return [
        for (var i = 0; i < points.length; i++)
          points[i].distanceTo(points[(i + 1) % points.length]),
      ];
    }

    final wide = sides();
    expect(wide[1], isNot(closeTo(wide[0], 0.1)));
    game.square = true;
    await pumpFrames(tester, 2);
    expect(game.halfArena.x, game.halfArena.y);
    final square = sides();
    for (final side in square) {
      expect(side, closeTo(square.first, 1e-6));
    }
  });

  testWidgets('a game from the last level goes round to the first, with '
      'more rocks, and a new game goes on from there', (tester) async {
    final last = levels.length - 1;
    final game = await pumpGame(tester, firstLevel: last);
    final reported = <int>[];
    game.onLevel = reported.add;
    expect(game.level, levels[last]);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    expect(game.wave, 1);
    expect(game.rocks, hasLength(levels[last].rocks));
    for (final rock in [...game.rocks]) {
      game.destroyRock(rock, split: false);
    }
    for (var i = 0; i < 300 && game.wave == 1; i++) {
      await pumpFrames(tester, 1);
    }
    expect(game.wave, 2);
    expect(game.level, levels.first);
    expect(game.rocks, hasLength(levels.first.rocks + 2));
    expect(reported, [last, 0]);
    for (var i = 0; i < 10 && game.state != StormState.over; i++) {
      game.hitCore(game.rocks.first);
      await pumpFrames(tester, 100);
    }
    expect(game.state, StormState.over);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    expect(game.state, StormState.playing);
    expect(game.wave, 2);
    expect(game.level, levels.first);
    expect(game.rocks, hasLength(levels.first.rocks + 2));
    expect(reported, [last, 0, 0]);
  });

  testWidgets('spent shots leave the list, so a resize can move the rest', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    for (final y in [-10.0, 10.0]) {
      final shot = ShotComponent(Vector2(20, y), Vector2.zero());
      game.shots.add(shot);
      game.world.add(shot);
    }
    await pumpFrames(tester, 2);
    // As a shot that hits a rock goes, while the player doesn't fire.
    final spent = game.shots.first
      ..dead = true
      ..removeFromParent();
    final kept = game.shots.last;
    await pumpFrames(tester, 2);
    expect(spent.isRemoved, isTrue);
    expect(game.shots, [kept]);
    final before = kept.body.position.clone();
    game.onGameResize(game.size + Vector2(200, 100));
    expect(kept.body.position, isNot(before));
  });

  testWidgets('a new arena takes the shots away, but not the shards', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    final arena = game.level;
    // The rocks shatter whole, so the next wave comes after its delay.
    for (final rock in [...game.rocks]) {
      game.destroyRock(rock, split: false);
    }
    await pumpFrames(tester, 2);
    expect(game.rocks, isEmpty);
    final shards = [...game.shards];
    expect(shards, isNotEmpty);
    // A shot fired late enough in the delay to outlive it.
    await pumpFrames(tester, 40);
    final shot = ShotComponent(Vector2(20, 0), Vector2.zero());
    game.shots.add(shot);
    game.world.add(shot);
    for (var i = 0; i < 120 && game.wave == 1; i++) {
      await pumpFrames(tester, 1);
    }
    expect(game.wave, 2);
    expect(game.level, isNot(arena));
    await pumpFrames(tester, 1);
    expect(shot.isRemoved, isTrue);
    expect(game.shots, isEmpty);
    expect(game.shards, containsAll(shards));
  });

  testWidgets('rocks pull no harder on resuming from speed 0', (tester) async {
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    final body = game.rocks.first.body;

    // How much the rock's velocity changes in the next frame.
    Future<double> nextChange() async {
      final before = body.linearVelocity.clone();
      await pumpFrames(tester, 1);
      return (body.linearVelocity - before).length;
    }

    final normal = await nextChange();
    expect(normal, greaterThan(0));
    game.speed = 0;
    await pumpFrames(tester, 100);
    game.speed = 1;
    // A frame's pull, not the 100 frames' that it stood still for.
    expect(await nextChange(), lessThan(2 * normal));
  });

  testWidgets('a finger sweeping round the castle turns the ship as much', (
    tester,
  ) async {
    // Tests run as on Android.
    expect(RockStormExample.turnsBySweep, isTrue);
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    final box = game.buildContext!.findRenderObject()! as RenderBox;
    final middle = game.camera.localToGlobal(Vector2.zero());
    final castle = box.localToGlobal(Offset(middle.x, middle.y));
    final start = game.core.ship.angle;

    // Where the finger is at [angle] round the castle, 200 pixels away.
    Offset round(double angle) => castle + Offset.fromDirection(angle, 200);

    // Expects the ship to point at [angle], which Flame may wrap, as closely
    // as Flame's 32-bit positions allow.
    void expectShip(double angle) {
      final off = game.core.ship.angle - angle;
      expect(math.sin(off), closeTo(0, 1e-4));
      expect(math.cos(off), closeTo(1, 1e-4));
    }

    // The ship points up: a finger below the castle doesn't turn it down.
    final gesture = await tester.startGesture(round(math.pi / 2));
    await pumpFrames(tester, 2);
    expectShip(start);
    // Sweeps the finger [eighths] of a turn round the castle, clockwise or,
    // if negative, anticlockwise, from [from], and lets a frame go.
    Future<double> sweep(double from, int eighths) async {
      for (var i = 1; i <= eighths.abs(); i++) {
        await gesture.moveTo(round(from + eighths.sign * i * math.pi / 4));
      }
      await pumpFrames(tester, 1);
      return from + eighths * math.pi / 4;
    }

    // Each quarter clockwise turns the ship a quarter, right away, keeping
    // its angle to the finger, and the whole turn once, back to where it
    // was.
    var at = await sweep(math.pi / 2, 2);
    expectShip(start + math.pi / 2);
    at = await sweep(at, 2);
    expectShip(start + math.pi);
    at = await sweep(at, 4);
    expectShip(start);
    // Turning back turns the ship back, without a jump.
    at = await sweep(at, -1);
    expectShip(start - math.pi / 4);
    // Across the castle's middle, the finger doesn't turn the ship.
    await gesture.moveTo(castle + const Offset(0, -10));
    await gesture.moveTo(round(at + math.pi));
    await pumpFrames(tester, 1);
    await gesture.up();
    expectShip(start - math.pi / 4);
  });

  testWidgets('rocks at the core end the game, and a key starts a new one', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    for (var life = RockStormExample.startLives; life > 0; life--) {
      expect(game.lives, life);
      final count = game.rocks.length;
      game.hitCore(game.rocks.first);
      // The rock shatters whole, instead of splitting.
      expect(game.rocks, hasLength(count - 1));
      expect(game.lives, life - 1);
      // While the core blinks, rocks cost no life.
      game.hitCore(game.rocks.first);
      expect(game.lives, life - 1);
      await pumpFrames(tester, 100);
    }
    expect(game.state, StormState.over);
    final reached = game.wave;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    expect(game.state, StormState.playing);
    expect(game.lives, RockStormExample.startLives);
    // The new game starts at the wave that the last one reached.
    expect(game.wave, reached);
    expect(game.score, 0);
  });

  // At speed 0, a new renderer's game has the same bodies and values.
  testWidgets('a new renderer goes on from where the game was', (tester) async {
    late RockStormExample game;
    Widget story(SvgRenderer renderer, {double speed = 1}) => MaterialApp(
      home: GameStory<RockStormExample, RockStormSnapshot>(
        renderer: renderer,
        create: (status, from) => game = RockStormExample.of(
          renderer,
          status,
          random: math.Random(1),
          // The later games take the first level from the snapshot.
          firstLevel: from == null ? 2 : 0,
          from: from,
        ),
        snapshot: (game) => game.snapshot,
        speed: speed,
      ),
    );
    await tester.pumpWidget(story(SvgRenderer.rasterizer));
    await pumpWhileLoading(tester, () => !game.isLoaded);
    await pumpFrames(tester, 5);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    // Turn the ship while it fires.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await pumpFrames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    game.shots.first.bounces = 2;
    game.destroyRock(game.rocks.first, push: Vector2(10, 0));
    // A life lost hides the ship while the core blinks.
    game.hitCore(game.rocks.first);
    final shapes = game.ring.body.shapes;
    game.ring
      ..hit(shapes[0], 10, 1)
      ..hit(shapes[1], 10, RingComponent.strength);
    await tester.pumpWidget(story(SvgRenderer.rasterizer, speed: 0));
    await pumpFrames(tester, 1);
    final snapshot = game.snapshot;
    expect(snapshot.state, StormState.playing);
    expect(snapshot.shots.map((shot) => shot.bounces), contains(2));
    expect(snapshot.shipAngle, isNot(-math.pi / 2));
    expect(snapshot.ring.left.where((left) => left == 0), hasLength(1));

    for (final renderer in [
      SvgRenderer.flameSvg,
      SvgRenderer.rasterizerCanvas,
    ]) {
      final last = game;
      await tester.pumpWidget(story(renderer, speed: 0));
      await pumpWhileLoading(tester, () => !game.isLoaded);
      expect(game, isNot(same(last)));
      await pumpFrames(tester, 2);
      final next = game.snapshot;
      final reason = renderer.label;
      expect(next.rocks, snapshot.rocks, reason: reason);
      expect(next.shots, snapshot.shots, reason: reason);
      expect(next.ring.body, snapshot.ring.body, reason: reason);
      expect(next.ring.left, snapshot.ring.left, reason: reason);
      expect(next.ring.cooldowns, snapshot.ring.cooldowns, reason: reason);
      expect(game.ring.segmentsLeft, StormShapes.ringSegments - 1);
      // The gone segment has no shape left for rocks to hit.
      expect(game.ring.body.shapes, hasLength(StormShapes.ringSegments - 1));
      expect(next.state, snapshot.state, reason: reason);
      expect(next.score, snapshot.score, reason: reason);
      expect(next.lives, snapshot.lives, reason: reason);
      expect(next.wave, snapshot.wave, reason: reason);
      expect(next.firstLevel, 2, reason: reason);
      expect(game.levelIndex, 2, reason: reason);
      expect(next.shipAngle, snapshot.shipAngle, reason: reason);
      expect(next.fireWait, snapshot.fireWait, reason: reason);
      expect(next.shield, snapshot.shield, reason: reason);
      expect(next.banner, snapshot.banner, reason: reason);
      expect(game.core.ship.scale.x, 0, reason: reason);
    }
    await tester.pumpWidget(const SizedBox());
  });
}

/// Whether [point] is inside [outline], by the crossings of a ray from it.
bool _inside(Offset point, List<Offset> outline) {
  var inside = false;
  for (var i = 0, j = outline.length - 1; i < outline.length; j = i++) {
    final a = outline[i];
    final b = outline[j];
    if ((a.dy > point.dy) != (b.dy > point.dy) &&
        point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}
