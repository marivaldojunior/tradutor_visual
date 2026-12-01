## 0.5.0

- Fase 5: `redeAtual` (`NetworkCapabilities`) e `espacoLivreEmBytes` (`StatFs`) no `PlataformaHostApi`; `modelosBaixados`, `baixarModelo` e `apagarModelo` (`RemoteModelManager`) no `TraducaoHostApi`. Apagar libera antes os `Translator` do cache que usam o idioma. Permissão `ACCESS_NETWORK_STATE`.

## 0.4.0

- Fase 4: reconhecedores chinês, japonês e coreano do ML Kit (modelos dentro do APK), criados sob demanda e guardados. `usarEscrita` no Pigeon escolhe o modelo, e cada `FrameDeTextoMsg` informa a `escrita` que leu o frame.

## 0.3.0

- Fase 3: `TraducaoHostApi` assíncrona (Pigeon) com o ML Kit Language ID (`identifyPossibleLanguages`, todos os candidatos com a confiança) e o ML Kit Translation (traduzir, consultar e baixar os modelos do par com `DownloadConditions`). Cache LRU de `Translator` por par, com `close()` adiado enquanto há uma chamada em andamento. `capturarPreview` copia o `PreviewView` em JPEG para o modo "congelar".

## 0.2.0

- Fase 1 (sem entrada própria): OCR latino ao vivo com CameraX e ML Kit.
- Fase 2: o `targetRotation` segue o display (`DisplayListener`), troca de lente, modo do preview (FILL/FIT) pelo Dart, e o frame envia o tamanho bruto, a `rotationDegrees`, a lente e a resolução do Preview. O vínculo do preview usa um número para ignorar o `dispose` atrasado.

## 0.1.0

- Fase 0: ponte mínima com Pigeon.
