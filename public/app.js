const elements = {
  petName: document.querySelector("#petName"),
  statusBadge: document.querySelector("#statusBadge"),
  eventText: document.querySelector("#eventText"),
  pet: document.querySelector("#pet"),
  face: document.querySelector("#face"),
  hungerValue: document.querySelector("#hungerValue"),
  energyValue: document.querySelector("#energyValue"),
  moodValue: document.querySelector("#moodValue"),
  healthValue: document.querySelector("#healthValue"),
  hungerBar: document.querySelector("#hungerBar"),
  energyBar: document.querySelector("#energyBar"),
  moodBar: document.querySelector("#moodBar"),
  buttons: [...document.querySelectorAll("[data-action]")]
};

let busy = false;

function setMeter(bar, value) {
  bar.style.width = `${Math.max(0, Math.min(100, value))}%`;
}

function moodToDataset(label) {
  const map = {
    "щасливий": "happy",
    "стомлений": "tired",
    "голодний": "hungry",
    "сумний": "sad",
    "спокійний": "calm"
  };

  return map[label] || "calm";
}

function render(state) {
  elements.petName.textContent = state.name;
  elements.statusBadge.textContent = state.status;
  elements.eventText.textContent = state.last_event;
  elements.face.textContent = state.face;
  elements.pet.dataset.mood = moodToDataset(state.mood_label);

  elements.hungerValue.textContent = state.hunger;
  elements.energyValue.textContent = state.energy;
  elements.moodValue.textContent = state.mood;
  elements.healthValue.textContent = `${state.health}%`;

  setMeter(elements.hungerBar, state.hunger);
  setMeter(elements.energyBar, state.energy);
  setMeter(elements.moodBar, state.mood);
}

async function loadState() {
  const response = await fetch("/api/pet");
  if (!response.ok) {
    throw new Error("Не вдалося отримати стан улюбленця");
  }

  render(await response.json());
}

async function sendAction(action) {
  if (busy) return;
  busy = true;
  elements.buttons.forEach((button) => {
    button.disabled = true;
  });

  try {
    const response = await fetch("/api/pet", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ action })
    });

    render(await response.json());
  } finally {
    busy = false;
    elements.buttons.forEach((button) => {
      button.disabled = false;
    });
  }
}

elements.buttons.forEach((button) => {
  button.addEventListener("click", () => sendAction(button.dataset.action));
});

loadState().catch((error) => {
  elements.eventText.textContent = error.message;
});

setInterval(() => {
  if (!busy) {
    loadState().catch(() => {});
  }
}, 1500);
