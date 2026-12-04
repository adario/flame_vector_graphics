/// Returns the GitHub link to a story's source, from its [path] under
/// `lib/stories/`.
String baseLink(String path) {
  const basePath =
      'https://github.com/adario/flame_vector_graphics/blob/main/'
      'lib/stories/';

  return '$basePath$path';
}
