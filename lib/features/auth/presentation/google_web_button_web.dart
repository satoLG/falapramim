import 'package:google_sign_in_web/web_only.dart' as gsi;
import 'package:material_ui/material_ui.dart';

Widget googleWebButton({required bool dark}) => gsi.renderButton(
  configuration: gsi.GSIButtonConfiguration(
    type: gsi.GSIButtonType.standard,
    theme: dark ? gsi.GSIButtonTheme.filledBlack : gsi.GSIButtonTheme.outline,
    size: gsi.GSIButtonSize.large,
    text: gsi.GSIButtonText.signinWith,
    shape: gsi.GSIButtonShape.pill,
    logoAlignment: gsi.GSIButtonLogoAlignment.left,
    minimumWidth: 260,
    locale: 'pt-BR',
  ),
);
