import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

/// Reduz imagens grandes antes do envio (largura máx. 1280 px, JPEG 75%).
/// Se o resultado ficar maior que o original, mantém o original.
Future<Uint8List> comprimirImagem(Uint8List original) =>
    compute(_comprimir, original);

Uint8List _comprimir(Uint8List bytes) {
  final imagem = img.decodeImage(bytes);
  if (imagem == null) return bytes;
  final reduzida =
      imagem.width > 1280 ? img.copyResize(imagem, width: 1280) : imagem;
  final jpg = Uint8List.fromList(img.encodeJpg(reduzida, quality: 75));
  return jpg.length < bytes.length ? jpg : bytes;
}

/// Troca a extensão do nome por .jpg (após a compressão).
String nomeJpg(String nome) {
  final i = nome.lastIndexOf('.');
  return '${i > 0 ? nome.substring(0, i) : nome}.jpg';
}

/// Nome seguro para o caminho no Storage.
String nomeSeguro(String nome) =>
    nome.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

String formatarTamanho(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String formatarDuracao(int ms) {
  final s = ms ~/ 1000;
  return '${(s ~/ 60).toString().padLeft(1, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}
