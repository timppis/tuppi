# Tuppi (Flutter prototype)

This repository contains a starter Flutter prototype for the Tuppi card game based on the rules in `rules.txt`.

## What is implemented

- 4-player trick-taking table model (North, East, South, West)
- 52-card deck and 13-card dealing
- Follow-suit enforcement
- Trick winner logic
- Hand scoring for `nolo`, `rami`, and `sooli` modes
- Running scoreboard with Tuppi reset rule (only one team accumulates points)
- Basic playable UI where South is the human player and others are simple AI

## Notes

- This is a foundation build intended to get gameplay moving quickly.
- Auction/bidding flow is not fully implemented yet; mode can be selected from the UI.
- In this prototype, South is treated as declarer in `rami` and `sooli`.

## Run

1. Install Flutter SDK.
2. From this folder run:
   - `flutter pub get`
   - `flutter run`
