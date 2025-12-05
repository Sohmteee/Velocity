class CommitData {
  final String hash;
  final String message;
  final String author;
  final String date;

  CommitData({
    required this.hash,
    required this.message,
    required this.author,
    required this.date,
  });

  factory CommitData.fromGitLog(String logLine) {
    // Example logLine: "hash|author|date|message"
    final parts = logLine.split('|');
    if (parts.length >= 4) {
      return CommitData(
        hash: parts[0],
        author: parts[1],
        date: parts[2],
        message: parts.sublist(3).join('|'),
      );
    }
    return CommitData(hash: '', message: logLine, author: '', date: '');
  }
}
