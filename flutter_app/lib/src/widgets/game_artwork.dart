import 'package:flutter/material.dart';

enum GameArtwork {
  memory(Color(0xff1459ae), Color(0xff3a93eb)),
  letters(Color(0xff6d3fb9), Color(0xff9b78ee)),
  verdict(Color(0xffb53a38), Color(0xffff8460)),
  search(Color(0xff006c65), Color(0xff24b99d));

  const GameArtwork(this.color, this.highlight);
  final Color color, highlight;
}

/// Small vector scenes made from the pieces used in each game.
class GameIllustration extends StatelessWidget {
  const GameIllustration(this.art, {super.key});
  final GameArtwork art;

  static const _gold = Color(0xffffcf54);
  static const _ink = Color(0xff183a6b);

  Widget _piece(
    double x,
    double y,
    double angle,
    Widget child, {
    double w = 50,
    double h = 50,
    Color color = Colors.white,
    double radius = 12,
  }) {
    return Positioned(
      top: y,
      left: x,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(color, art.color, .38)!,
                offset: const Offset(0, 4),
              ),
              const BoxShadow(
                color: Color(0x39112b53),
                blurRadius: 8,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _letter(String letter) => Text(
    letter,
    textScaler: TextScaler.noScaling,
    style: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w900,
      color: art.color,
      height: 1.1,
    ),
  );

  List<Widget> _scene() {
    switch (art) {
      case GameArtwork.memory:
        return [
          _piece(
            23,
            27,
            -.28,
            const Icon(Icons.star_rounded, size: 40, color: _gold),
            w: 66,
            h: 88,
          ),
          _piece(
            67,
            40,
            .22,
            const Icon(Icons.star_rounded, size: 44, color: _ink),
            w: 66,
            h: 88,
            color: _gold,
          ),
        ];
      case GameArtwork.letters:
        return [
          _piece(50, 18, .13, _letter('A')),
          _piece(22, 76, -.14, _letter('B'), color: _gold),
          _piece(82, 73, .19, _letter('C')),
        ];
      case GameArtwork.verdict:
        return [
          _piece(
            18,
            22,
            -.19,
            const Icon(Icons.close_rounded, size: 43, color: Color(0xffcb4340)),
            w: 72,
            h: 72,
            radius: 36,
          ),
          _piece(
            63,
            56,
            .15,
            const Icon(Icons.check_rounded, size: 51, color: Colors.white),
            w: 76,
            h: 76,
            radius: 38,
            color: const Color(0xff057567),
          ),
        ];
      case GameArtwork.search:
        return [
          _piece(
            31,
            24,
            -.13,
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final line in ['L U N', 'V O S', 'T A E'])
                  Container(
                    width: 82,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: line == 'V O S' ? _gold : null,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        line,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            w: 98,
            h: 98,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [art.color, art.highlight],
          ),
        ),
        child: SizedBox.expand(
          child: FittedBox(
            child: SizedBox(
              width: 160,
              height: 152,
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x18ffffff),
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 15,
                    right: 17,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 20,
                      color: Color(0xcfffffff),
                    ),
                  ),
                  const Positioned(
                    bottom: 14,
                    left: 12,
                    child: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: Color(0xcfffffff),
                    ),
                  ),
                  ..._scene(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
