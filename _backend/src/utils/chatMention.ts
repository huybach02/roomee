/** Nội dung tin lưu người được nhắc dạng `@[userId]`. */
const MENTION_TOKEN =
  /@\[([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\]/gi;

export function parseMentionIds(content: string): string[] {
  return [
    ...new Set(
      [...content.matchAll(MENTION_TOKEN)].map((match) =>
        match[1].toLowerCase(),
      ),
    ),
  ];
}

/** Thay token bằng `@<tên>`; người không có trong `names` thì giữ nguyên token. */
export function renderMentions(
  content: string,
  names: Map<string, string>,
): string {
  return content.replace(MENTION_TOKEN, (token, userId: string) => {
    const name = names.get(userId.toLowerCase());
    return name === undefined ? token : `@${name}`;
  });
}
