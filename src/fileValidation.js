export const MAX_FILE_SIZE = 50 * 1024 * 1024;

export function validateDocxFile(file) {
  if (!file) {
    return "Choose a DOCX file to continue.";
  }

  if (!file.name.toLowerCase().endsWith(".docx")) {
    return "That isn’t a DOCX file. Choose a file ending in .docx.";
  }

  if (file.size === 0) {
    return "That DOCX file is empty.";
  }

  if (file.size > MAX_FILE_SIZE) {
    return "That DOCX is larger than 50 MB and can’t be opened safely.";
  }

  return null;
}
