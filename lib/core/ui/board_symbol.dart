import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Símbolos que a pessoa escolhe para identificar cada prancha
/// (arquivos em `assets/symbols`, desenhos Lucide, licença ISC).
///
/// São muitos de propósito: cada prancha pode ter o seu sem repetir.
/// O nome em português serve para leitores de tela.
const boardSymbols = <String, String>{
  'utensils': 'Refeição',
  'apple': 'Fruta',
  'cupSoda': 'Bebida',
  'droplet': 'Água',
  'iceCream': 'Sorvete',
  'cookie': 'Lanche',
  'house': 'Casa',
  'bed': 'Dormir',
  'school': 'Escola',
  'book': 'Livro',
  'shirt': 'Roupa',
  'pill': 'Remédio',
  'car': 'Carro',
  'bike': 'Bicicleta',
  'mapPin': 'Lugar',
  'cart': 'Compras',
  'user': 'Pessoa',
  'users': 'Família',
  'baby': 'Bebê',
  'hand': 'Mão',
  'message': 'Conversa',
  'smile': 'Feliz',
  'frown': 'Triste',
  'heart': 'Carinho',
  'gamepad': 'Jogo',
  'music': 'Música',
  'tv': 'TV',
  'palette': 'Desenho',
  'camera': 'Foto',
  'gift': 'Presente',
  'star': 'Estrela',
  'sun': 'Dia',
  'moon': 'Noite',
  'cloudRain': 'Chuva',
  'leaf': 'Natureza',
  'sprout': 'Planta',
  'cat': 'Bicho',
  'fish': 'Peixe',
  'clock': 'Hora',
  'calendar': 'Agenda',
  'zap': 'Energia',
};

/// O primeiro símbolo que nenhuma outra prancha usa (ou o primeiro de
/// todos, se já usaram todos).
String firstFreeSymbol(Iterable<String?> used) {
  final taken = used.whereType<String>().toSet();
  return boardSymbols.keys.firstWhere(
    (s) => !taken.contains(s),
    orElse: () => boardSymbols.keys.first,
  );
}

/// Desenha um símbolo de prancha na cor do texto em volta (ou [color]).
class BoardSymbol extends StatelessWidget {
  const BoardSymbol(this.name, {super.key, this.size = 24, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint =
        color ??
        IconTheme.of(context).color ??
        DefaultTextStyle.of(context).style.color;
    final known = boardSymbols.containsKey(name);
    return Semantics(
      label: boardSymbols[name],
      child: SizedBox.square(
        dimension: size,
        child: known
            ? SvgPicture.asset(
                'assets/symbols/$name.svg',
                width: size,
                height: size,
                colorFilter: tint == null
                    ? null
                    : ColorFilter.mode(tint, BlendMode.srcIn),
              )
            : null,
      ),
    );
  }
}
