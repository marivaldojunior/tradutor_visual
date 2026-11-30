/// O sistema de escrita do reconhecedor de texto do ML Kit.
///
/// Cada valor é um modelo diferente no Kotlin. O reconhecedor latino só lê
/// o alfabeto latino. Os reconhecedores chinês, japonês e coreano leem a
/// própria escrita **e** o alfabeto latino
/// (developers.google.com/ml-kit/vision/text-recognition/v2).
enum Escrita {
  latina('Latina'),
  chinesa('Chinesa'),
  japonesa('Japonesa'),
  coreana('Coreana');

  const Escrita(this.nome);

  final String nome;

  bool get cjk => this != latina;
}
