function splitWords(input: string): string[] {
  return input
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1 $2")
    .split(/[^A-Za-z0-9]+/)
    .filter(Boolean);
}

export function toPascalCase(input: string): string {
  return splitWords(input)
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join("");
}

export function toCamelCase(input: string): string {
  const pascal = toPascalCase(input);
  return pascal.charAt(0).toLowerCase() + pascal.slice(1);
}

export function toSnakeCase(input: string): string {
  return input
    .replace(/([a-z0-9])([A-Z])/g, "$1_$2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1_$2")
    .toLowerCase();
}

export function toKebabCase(input: string): string {
  return toSnakeCase(input).replaceAll("_", "-");
}

export function toUpperSnakeCase(input: string): string {
  return toSnakeCase(input).toUpperCase();
}

export function toWords(input: string): string {
  return splitWords(input).join(" ");
}

function pluralizeWord(word: string): string {
  if (/[^aeiou]y$/i.test(word)) return `${word.slice(0, -1)}ies`;
  if (/(s|x|z|ch|sh)$/i.test(word)) return `${word}es`;
  return `${word}s`;
}

export function pluralizeIdentifier(input: string): string {
  const match = input.match(/([A-Z]?[a-z0-9]+)$/);
  if (!match) return `${input}s`;

  const word = match[1];
  return `${input.slice(0, input.length - word.length)}${pluralizeWord(word)}`;
}
