# ai_server.py
import os
import tempfile
from contextlib import asynccontextmanager
from pathlib import Path

import torch
from PIL import Image
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse
from pydantic import BaseModel
import uvicorn

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

pipe = None


@asynccontextmanager
async def lifespan(app: FastAPI):
    global pipe
    print("🔄 Загрузка Stable Diffusion...")

    from diffusers import StableDiffusionPipeline

    pipe = StableDiffusionPipeline.from_pretrained(
        "runwayml/stable-diffusion-v1-5",
        torch_dtype=torch.float16,
        safety_checker=None
    )
    pipe.to("cuda")
    pipe.enable_attention_slicing()

    print("✅ Готово!")
    yield


app = FastAPI(lifespan=lifespan)


class GenerateRequest(BaseModel):
    prompt: str
    id: int = 0


@app.get("/status")
async def status():
    return {"ready": pipe is not None, "mode": "2D"}


@app.post("/generate")
async def generate(req: GenerateRequest):
    print(f"🎨 {req.prompt}")

    # Генерируем картинку
    image = pipe(
        req.prompt,
        num_inference_steps=20,
        guidance_scale=7.5
    ).images[0]

    # Сохраняем
    output_dir = Path(tempfile.gettempdir()) / "genesis_generated"
    output_dir.mkdir(exist_ok=True)
    output_path = output_dir / f"img_{req.id}.png"
    image.save(str(output_path))

    print(f"✅ {output_path}")

    return {
        "status": "success",
        "id": req.id,
        "image_path": str(output_path),
        "download_url": f"/download/img_{req.id}.png"
    }


@app.get("/download/{filename}")
async def download(filename: str):
    filepath = Path(tempfile.gettempdir()) / "genesis_generated" / filename
    if filepath.exists():
        return FileResponse(str(filepath))
    raise HTTPException(404)


if __name__ == "__main__":
    print("🚀 Genesis 2D Server")
    uvicorn.run(app, host="127.0.0.1", port=9876)