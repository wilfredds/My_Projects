{{flutter_js}}
{{flutter_build_config}}

// The preview says nothing leaves the page except weather requests the rider
// allowed (docs/PRIVACY.md). Left alone, Flutter's web engine fetches a
// fallback font from Google's servers (fonts.gstatic.com) the first time it
// has to draw a character the bundled font lacks - an emoji typed into a
// name, for example - telling Google the visitor's address and which script
// was needed. Pointing the fallback at a folder of this page that does not
// exist keeps that request at home: such characters show as empty boxes.
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'assets/no-fallback-fonts/',
  },
});
