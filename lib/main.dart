import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

void main() {
  runApp(const TuppiApp());
}

class TuppiApp extends StatelessWidget {
  const TuppiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tuppi',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const TuppiGamePage(),
    );
  }
}

enum Suit { clubs, diamonds, hearts, spades }

extension SuitX on Suit {
  bool get isRed => this == Suit.hearts || this == Suit.diamonds;
  String get symbol => switch (this) {
        Suit.clubs => '♣',
        Suit.diamonds => '♦',
        Suit.hearts => '♥',
        Suit.spades => '♠',
      };
}

enum Rank {
  two,
  three,
  four,
  five,
  six,
  seven,
  eight,
  nine,
  ten,
  jack,
  queen,
  king,
  ace
}

extension RankX on Rank {
  int trickValue({required bool aceLow}) => switch (this) {
        Rank.ace => aceLow ? 1 : 14,
        Rank.king => 13,
        Rank.queen => 12,
        Rank.jack => 11,
        Rank.ten => 10,
        Rank.nine => 9,
        Rank.eight => 8,
        Rank.seven => 7,
        Rank.six => 6,
        Rank.five => 5,
        Rank.four => 4,
        Rank.three => 3,
        Rank.two => 2,
      };

  String get label => switch (this) {
        Rank.ace => 'A',
        Rank.king => 'K',
        Rank.queen => 'Q',
        Rank.jack => 'J',
        Rank.ten => '10',
        Rank.nine => '9',
        Rank.eight => '8',
        Rank.seven => '7',
        Rank.six => '6',
        Rank.five => '5',
        Rank.four => '4',
        Rank.three => '3',
        Rank.two => '2',
      };
}

class PlayingCard {
  const PlayingCard(this.suit, this.rank);

  final Suit suit;
  final Rank rank;

  bool get canUseAsBid => rank.index >= Rank.three.index && rank.index <= Rank.ten.index;
  String get shortLabel => '${rank.label}${suit.symbol}';

  String get assetPath {
    final rankName = switch (rank) {
      Rank.ace => 'ace',
      Rank.king => 'king',
      Rank.queen => 'queen',
      Rank.jack => 'jack',
      Rank.ten => '10',
      Rank.nine => '9',
      Rank.eight => '8',
      Rank.seven => '7',
      Rank.six => '6',
      Rank.five => '5',
      Rank.four => '4',
      Rank.three => '3',
      Rank.two => '2',
    };
    final suitName = switch (suit) {
      Suit.clubs => 'clubs',
      Suit.diamonds => 'diamonds',
      Suit.hearts => 'hearts',
      Suit.spades => 'spades',
    };
    return 'assets/cards/${rankName}_of_${suitName}.svg';
  }
}

enum PlayerPosition { north, east, south, west }

extension PlayerPositionX on PlayerPosition {
  static const List<PlayerPosition> clockwise = [
    PlayerPosition.north,
    PlayerPosition.east,
    PlayerPosition.south,
    PlayerPosition.west,
  ];

  PlayerPosition get next {
    final idx = clockwise.indexOf(this);
    return clockwise[(idx + 1) % clockwise.length];
  }

  PlayerPosition get rightSide {
    final idx = clockwise.indexOf(this);
    return clockwise[(idx - 1 + clockwise.length) % clockwise.length];
  }

  bool get isNorthSouth => this == PlayerPosition.north || this == PlayerPosition.south;
  String get label => name[0].toUpperCase() + name.substring(1);
}

enum GameMode { nolo, rami, sooli }
enum BidChoice { nolo, rami }

class TuppiGamePage extends StatefulWidget {
  const TuppiGamePage({super.key});

  @override
  State<TuppiGamePage> createState() => _TuppiGamePageState();
}

class _TuppiGamePageState extends State<TuppiGamePage> {
  final Random _rng = Random();
  final Map<PlayerPosition, List<PlayingCard>> _hands = {};
  final Map<PlayerPosition, PlayingCard> _currentTrick = {};
  final Map<PlayerPosition, PlayingCard> _lastCompletedTrick = {};
  final Map<PlayerPosition, int> _tricksByPlayer = {
    for (final p in PlayerPosition.values) p: 0,
  };

  final Map<String, int> _score = {'NS': 0, 'EW': 0};
  Map<String, int> _lastHandPoints = {'NS': 0, 'EW': 0};
  int _handNumber = 1;
  int _handStartNsScore = 0;
  int _handStartEwScore = 0;

  PlayerPosition _dealer = PlayerPosition.north;
  PlayerPosition _leader = PlayerPosition.north;
  PlayerPosition _turn = PlayerPosition.north;
  PlayerPosition? _sooliDeclarer;
  bool? _ramiDeclarerTeamIsNs;
  Suit? _ledSuit;
  GameMode? _mode;
  final Map<PlayerPosition, BidChoice> _bids = {};
  bool _biddingComplete = false;
  bool _waitingForNextTrick = false;
  bool _matchFinished = false;
  String _status = '';
  bool _handFinished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startNewHand();
    });
  }

  Widget _cardImage(PlayingCard card, {double width = 56}) {
    return SvgPicture.asset(
      card.assetPath,
      width: width,
      semanticsLabel: card.shortLabel,
      placeholderBuilder: (context) => SizedBox(
        width: width,
        height: width * 1.4,
        child: Center(child: Text(card.shortLabel)),
      ),
    );
  }

  Future<BidChoice?> _promptSouthBid() async {
    return showDialog<BidChoice>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        Offset dialogOffset = const Offset(0, 0);
        return StatefulBuilder(
          builder: (context, setLocalState) => SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                  ),
                ),
                Center(
                  child: Transform.translate(
                    offset: dialogOffset,
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        setLocalState(() {
                          dialogOffset += details.delta;
                        });
                      },
                      child: Material(
                        color: Colors.transparent,
                        child: AlertDialog(
                          title: const Text('Your bid'),
                          content: const Text('Cards are dealt. Choose NOLO or RAMI.\n(Drag this dialog to move it.)'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, BidChoice.nolo),
                              child: const Text('NOLO'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, BidChoice.rami),
                              child: const Text('RAMI'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  BidChoice _pickAiBid(PlayerPosition player) {
    final hand = _hands[player] ?? const <PlayingCard>[];
    final highCards = hand.where((c) => c.rank.trickValue(aceLow: false) >= 11).length;
    return highCards >= 4 ? BidChoice.rami : BidChoice.nolo;
  }

  Future<void> _runBiddingRound() async {
    _bids.clear();
    _ramiDeclarerTeamIsNs = null;
    final revealOrder = _fullOrderFrom(_dealer.next);
    for (final player in revealOrder) {
      if (player == PlayerPosition.south) {
        final bid = await _promptSouthBid();
        if (!mounted || bid == null) return;
        _bids[player] = bid;
      } else {
        _bids[player] = _pickAiBid(player);
      }

      // RAMI dominates: once declared, no further players reveal bids.
      if (_bids[player] == BidChoice.rami) {
        _ramiDeclarerTeamIsNs = player.isNorthSouth;
        break;
      }
    }

    final anyRami = _bids.values.any((b) => b == BidChoice.rami);
    _mode = anyRami ? GameMode.rami : GameMode.nolo;
    _sooliDeclarer = null;
    _leader = _initialLeader();
    _turn = _leader;
    _biddingComplete = true;
    _status = 'Bidding done (${_mode?.name.toUpperCase() ?? 'NOLO'}). ${_turn.label} to play.';
    setState(() {});
    _runAiTurns();
  }

  void _startNewHand() {
    if (_matchFinished) return;
    _handStartNsScore = _score['NS'] ?? 0;
    _handStartEwScore = _score['EW'] ?? 0;
    final deck = _makeDeck()..shuffle(_rng);
    final ordered = _fullOrderFrom(_dealer.rightSide);
    _hands
      ..clear()
      ..addEntries(PlayerPosition.values.map((p) => MapEntry(p, <PlayingCard>[])));

    for (var i = 0; i < 52; i++) {
      _hands[ordered[i % ordered.length]]!.add(deck[i]);
    }

    for (final hand in _hands.values) {
      hand.sort((a, b) {
        final suitCmp = a.suit.index.compareTo(b.suit.index);
        if (suitCmp != 0) return suitCmp;
        return b.rank.trickValue(aceLow: false).compareTo(a.rank.trickValue(aceLow: false));
      });
    }

    _currentTrick.clear();
    _lastCompletedTrick.clear();
    _ledSuit = null;
    _tricksByPlayer.updateAll((_, __) => 0);
    _handFinished = false;
    _waitingForNextTrick = false;
    _biddingComplete = false;
    _mode = null;
    _sooliDeclarer = null;
    _ramiDeclarerTeamIsNs = null;
    _leader = _dealer.next;
    _turn = _leader;
    _status = 'Cards dealt. Waiting for bids.';
    setState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runBiddingRound();
    });
  }

  void _restartMatch() {
    _score['NS'] = 0;
    _score['EW'] = 0;
    _lastHandPoints = {'NS': 0, 'EW': 0};
    _handNumber = 1;
    _dealer = PlayerPosition.north;
    _matchFinished = false;
    _startNewHand();
  }

  List<PlayingCard> _makeDeck() {
    final deck = <PlayingCard>[];
    for (final suit in Suit.values) {
      for (final rank in Rank.values) {
        deck.add(PlayingCard(suit, rank));
      }
    }
    return deck;
  }

  PlayerPosition _initialLeader() {
    switch (_mode ?? GameMode.nolo) {
      case GameMode.nolo:
        return _dealer.next;
      case GameMode.rami:
        // Prototype rule: assume South made first red bid.
        return PlayerPosition.south.rightSide;
      case GameMode.sooli:
        final declarer = _sooliDeclarer ?? PlayerPosition.south;
        return declarer.next;
    }
  }

  List<PlayerPosition> _fullOrderFrom(PlayerPosition start) {
    final result = <PlayerPosition>[];
    var p = start;
    for (var i = 0; i < PlayerPosition.values.length; i++) {
      result.add(p);
      p = p.next;
    }
    return result;
  }

  List<PlayerPosition> _activeOrderFrom(PlayerPosition start) {
    final result = <PlayerPosition>[];
    var p = start;
    for (var i = 0; i < PlayerPosition.values.length; i++) {
      if (_isActive(p)) {
        result.add(p);
      }
      p = p.next;
    }
    return result;
  }

  bool _isActive(PlayerPosition p) {
    if (_mode != GameMode.sooli || _sooliDeclarer == null) return true;
    final partnerSitsOut = _partnerOf(_sooliDeclarer!);
    return p != partnerSitsOut;
  }

  PlayerPosition _partnerOf(PlayerPosition p) {
    switch (p) {
      case PlayerPosition.north:
        return PlayerPosition.south;
      case PlayerPosition.south:
        return PlayerPosition.north;
      case PlayerPosition.east:
        return PlayerPosition.west;
      case PlayerPosition.west:
        return PlayerPosition.east;
    }
  }

  bool _isLegalPlay(PlayerPosition player, PlayingCard card) {
    if (!_biddingComplete || _waitingForNextTrick || _turn != player || _handFinished) return false;
    final led = _ledSuit;
    if (led == null) return true;
    final hand = _hands[player]!;
    final hasLedSuit = hand.any((c) => c.suit == led);
    if (!hasLedSuit) return true;
    return card.suit == led;
  }

  void _playCard(PlayerPosition player, PlayingCard card) {
    if (!_isLegalPlay(player, card)) return;
    _hands[player]!.remove(card);
    _currentTrick[player] = card;
    _ledSuit ??= card.suit;

    if (_currentTrick.length == _activePlayers().length) {
      _resolveTrick();
    } else {
      _turn = _nextActive(_turn);
      _status = '${_turn.label} to play.';
    }
    setState(() {});
  }

  void _resolveTrick() {
    final led = _ledSuit!;
    final aceLow = _mode == GameMode.sooli;
    final contenders = _currentTrick.entries.where((e) => e.value.suit == led);
    final winner = contenders.reduce(
      (a, b) => a.value.rank.trickValue(aceLow: aceLow) >= b.value.rank.trickValue(aceLow: aceLow) ? a : b,
    );
    _tricksByPlayer[winner.key] = _tricksByPlayer[winner.key]! + 1;

    _status = '${winner.key.label} wins trick with ${winner.value.shortLabel}.';
    _leader = winner.key;
    _turn = _leader;
    _lastCompletedTrick
      ..clear()
      ..addAll(_currentTrick);
    _currentTrick.clear();
    _ledSuit = null;

    final anyCardsLeft = _hands.values.any((h) => h.isNotEmpty);
    if (!anyCardsLeft) {
      _finishHand();
    } else {
      _waitingForNextTrick = true;
      _status = '$_status All cards shown. Tap Next Trick to continue.';
    }
  }

  void _startNextTrick() {
    if (!_waitingForNextTrick || _handFinished) return;
    _waitingForNextTrick = false;
    _status = 'Next trick starts. ${_turn.label} to play.';
    setState(() {});
    _runAiTurns();
  }

  void _finishHand() {
    _handFinished = true;
    final nsTricks = (_tricksByPlayer[PlayerPosition.north] ?? 0) + (_tricksByPlayer[PlayerPosition.south] ?? 0);
    final ewTricks = (_tricksByPlayer[PlayerPosition.east] ?? 0) + (_tricksByPlayer[PlayerPosition.west] ?? 0);

    final points = _scoreHand(nsTricks: nsTricks, ewTricks: ewTricks);
    _lastHandPoints = points;
    _applyScore(points);

    String? winner;
    if (_handStartNsScore > _handStartEwScore) {
      if (_score['EW']! >= 52) winner = 'East/West';
    } else if (_handStartEwScore > _handStartNsScore) {
      if (_score['NS']! >= 52) winner = 'North/South';
    } else {
      // If hand started tied, allow either side to close the match.
      if (_score['NS']! >= 52) winner = 'North/South';
      if (_score['EW']! >= 52) winner = 'East/West';
    }

    _status =
        'Hand complete. Tricks NS:$nsTricks EW:$ewTricks. Hand points NS:${points['NS']} EW:${points['EW']}.';
    if (winner != null) {
      _matchFinished = true;
      _status = 'Game over: $winner wins. $_status';
    }

    _dealer = _dealer.next;
    _handNumber += 1;
  }

  Map<String, int> _scoreHand({required int nsTricks, required int ewTricks}) {
    switch (_mode ?? GameMode.nolo) {
      case GameMode.nolo:
        if (nsTricks == ewTricks) return {'NS': 0, 'EW': 0};
        if (nsTricks < ewTricks) return {'NS': 7 - nsTricks, 'EW': 0};
        return {'NS': 0, 'EW': 7 - ewTricks};
      case GameMode.rami:
        final declarerTeamIsNs = _ramiDeclarerTeamIsNs ?? true;
        if (nsTricks == ewTricks) return {'NS': 0, 'EW': 0};
        if (declarerTeamIsNs && nsTricks > ewTricks) {
          return {'NS': (nsTricks - 6) * 4, 'EW': 0};
        }
        if (!declarerTeamIsNs && ewTricks > nsTricks) {
          return {'NS': 0, 'EW': (ewTricks - 6) * 4};
        }
        // If the non-RAMI team wins, award doubled RAMI points.
        if (ewTricks > nsTricks) return {'NS': 0, 'EW': (ewTricks - 6) * 8};
        return {'NS': (nsTricks - 6) * 8, 'EW': 0};
      case GameMode.sooli:
        final declarer = _sooliDeclarer ?? PlayerPosition.south;
        final declarerTricks = _tricksByPlayer[declarer] ?? 0;
        final declarerIsNs = declarer.isNorthSouth;
        if (declarerTricks == 0) {
          return declarerIsNs ? {'NS': 24, 'EW': 0} : {'NS': 0, 'EW': 24};
        }
        return declarerIsNs ? {'NS': 0, 'EW': 24} : {'NS': 24, 'EW': 0};
    }
  }

  void _applyScore(Map<String, int> handPoints) {
    final ns = handPoints['NS'] ?? 0;
    final ew = handPoints['EW'] ?? 0;
    if (ns > 0 && _score['EW']! > 0) {
      _score['EW'] = 0;
    }
    if (ew > 0 && _score['NS']! > 0) {
      _score['NS'] = 0;
    }
    _score['NS'] = _score['NS']! + ns;
    _score['EW'] = _score['EW']! + ew;
  }

  PlayerPosition _nextActive(PlayerPosition player) {
    var p = player.next;
    while (!_isActive(p)) {
      p = p.next;
    }
    return p;
  }

  List<PlayerPosition> _activePlayers() {
    return _activeOrderFrom(_leader);
  }

  void _runAiTurns() {
    while (_biddingComplete && !_handFinished && !_waitingForNextTrick && _turn != PlayerPosition.south) {
      final hand = _hands[_turn]!;
      final legal = hand.where((c) => _isLegalPlay(_turn, c)).toList();
      if (legal.isEmpty) break;
      _playCard(_turn, legal.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final southHand = _hands[PlayerPosition.south] ?? const <PlayingCard>[];
    final legalSouthCards = southHand.where((c) => _isLegalPlay(PlayerPosition.south, c)).toSet();
    final nsTricks = (_tricksByPlayer[PlayerPosition.north] ?? 0) + (_tricksByPlayer[PlayerPosition.south] ?? 0);
    final ewTricks = (_tricksByPlayer[PlayerPosition.east] ?? 0) + (_tricksByPlayer[PlayerPosition.west] ?? 0);
    final totalCardsInHands = _hands.values.fold<int>(0, (sum, hand) => sum + hand.length);
    final hasFirstCardBeenPlayed = totalCardsInHands < 52;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tuppi Prototype'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_matchFinished)
                  FilledButton(
                    onPressed: _restartMatch,
                    child: const Text('Start New Game'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Match score (cumulative) - NS:${_score['NS']}  EW:${_score['EW']}'),
            const SizedBox(height: 4),
            Text('Last hand points - NS:${_lastHandPoints['NS']}  EW:${_lastHandPoints['EW']}'),
            const SizedBox(height: 4),
            Text('Hand #$_handNumber'),
            const SizedBox(height: 8),
            Text('Tricks this hand - NS:$nsTricks  EW:$ewTricks'),
            const SizedBox(height: 8),
            Text('Mode: ${_mode?.name.toUpperCase() ?? 'BIDDING...'}'),
            const SizedBox(height: 8),
            Text(_status),
            const Divider(height: 24),
            if (!hasFirstCardBeenPlayed)
              Text(
                'Bids: ${PlayerPosition.values.map((p) => '${p.label}:${_bids[p]?.name.toUpperCase() ?? 'HIDDEN'}').join('  ')}',
              ),
            if (!hasFirstCardBeenPlayed) const SizedBox(height: 8),
            Text('Current turn: ${_turn.label}'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _currentTrick.entries
                  .map((e) => Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${e.key.label}: '),
                        _cardImage(e.value, width: 36),
                      ]))
                  .toList(),
            ),
            const SizedBox(height: 8),
            if (_lastCompletedTrick.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _lastCompletedTrick.entries
                    .map((e) => Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Last ${e.key.label}: '),
                          _cardImage(e.value, width: 36),
                        ]))
                    .toList(),
              ),
            const SizedBox(height: 8),
            if (_waitingForNextTrick)
              FilledButton(
                onPressed: _startNextTrick,
                child: const Text('Next Trick'),
              ),
            const Divider(height: 24),
            Text('Your hand (${southHand.length} cards)'),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: southHand.map((card) {
                    final enabled = _turn == PlayerPosition.south && legalSouthCards.contains(card);
                    return GestureDetector(
                      onTap: enabled
                          ? () {
                              _playCard(PlayerPosition.south, card);
                              _runAiTurns();
                            }
                          : null,
                      child: Opacity(
                        opacity: enabled ? 1 : 0.45,
                        child: _cardImage(card),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Bidding notes: rules allow only 3..10 as silent bid cards, black=nolo, red=rami.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
