import 'dart:math' as math;

import 'package:flame/components.dart' show Vector2;
import 'package:flame_vector_graphics/commons/game_story.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/castle_component.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/storm_bodies.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_shapes.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_while_loading.dart';

/// Pumps the game with [renderer], and waits for it to load.
Future<RockStormExample> pumpGame(
  WidgetTester tester, {
  SvgRenderer renderer = SvgRenderer.rasterizer,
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
    expect(ring.hit(shapes[0], speed - 0.1, RockSize.large.damage), isFalse);
    expect(ring.hit(shapes[0], speed, RockSize.large.damage), isTrue);
    expect(ring.segmentsLeft, segments - 1);
    expect(ring.hit(shapes[1], speed, RockSize.small.damage), isFalse);
    // A hit right after another one does nothing.
    expect(ring.hit(shapes[1], speed, RockSize.medium.damage), isFalse);
    await pumpFrames(tester, 8);
    expect(ring.hit(shapes[1], speed, RockSize.medium.damage), isTrue);
    expect(ring.segmentsLeft, segments - 2);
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
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await pumpFrames(tester, 2);
    expect(game.state, StormState.playing);
    expect(game.lives, RockStormExample.startLives);
    expect(game.wave, 1);
    expect(game.score, 0);
  });
}
