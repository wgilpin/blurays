// Camera capture + library file picker, with client-side downscale.
// Per research §R7: max 2048px long edge, JPEG quality 0.85.
const MAX_EDGE = 2048;
const JPEG_QUALITY = 0.85;

async function fileToDownscaledBlob(file) {
  if (!file.type.startsWith("image/")) {
    throw new Error("not_an_image");
  }
  const bitmap = await createImageBitmap(file);
  const longEdge = Math.max(bitmap.width, bitmap.height);
  let { width, height } = bitmap;
  if (longEdge > MAX_EDGE) {
    const scale = MAX_EDGE / longEdge;
    width = Math.round(bitmap.width * scale);
    height = Math.round(bitmap.height * scale);
  }
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext("2d");
  ctx.drawImage(bitmap, 0, 0, width, height);
  return await new Promise((resolve, reject) => {
    canvas.toBlob(
      (blob) =>
        blob ? resolve(blob) : reject(new Error("toBlob_returned_null")),
      "image/jpeg",
      JPEG_QUALITY
    );
  });
}

export async function uploadPhoto({ file, purpose }) {
  const blob = await fileToDownscaledBlob(file);
  const form = new FormData();
  form.append("photo", blob, "photo.jpg");
  form.append("purpose", purpose);
  const response = await fetch("/api/recognise", {
    method: "POST",
    body: form,
  });
  if (!response.ok) {
    const text = await response.text().catch(() => "");
    throw new Error(`recognise_failed_${response.status}:${text}`);
  }
  return await response.json();
}

export function bindCameraButtons({ buttonId, fileInputId, onPicked }) {
  const button = document.getElementById(buttonId);
  const fileInput = document.getElementById(fileInputId);
  if (!button || !fileInput) return;
  button.addEventListener("click", () => fileInput.click());
  fileInput.addEventListener("change", async (event) => {
    const file = event.target.files && event.target.files[0];
    if (!file) return;
    try {
      await onPicked(file);
    } catch (err) {
      console.error("camera: onPicked failed", err);
    } finally {
      // Reset so picking the same file twice still triggers change.
      event.target.value = "";
    }
  });
}
