import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Licenças que não vêm nos pacotes: a Plus Jakarta Sans e a Inter vêm como
/// asset, com a OFL ao lado. Os Material Symbols (Apache 2.0) entram pela
/// licença do pacote `material_symbols_icons`. Aparecem em Ajustes › Código
/// aberto e licenças.
void registerTinoLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Plus Jakarta Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('assets/fonts/OFL-Inter.txt'));
  });
}
