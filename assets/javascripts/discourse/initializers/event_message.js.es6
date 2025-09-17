// plugins/gipso-event-participation/assets/javascripts/discourse/initializers/event_message.js
import { withPluginApi } from "discourse/lib/plugin-api";

export default {
  name: "gipso-event-message",

  initialize() {
    console.log("[event-message] initialize called");
    withPluginApi("1.25.0", (api) => {
      console.log("[event-message] withPluginApi callback fired");

api.decorateCooked(($post, helper) => {
  const model = helper?.getModel?.();
  if (!model || model.post_number !== 1) return;

  const postEl = $post?.[0];
  if (!postEl) return;                 // <— extra guard

  const eventDiv = postEl.querySelector(".discourse-post-event");
  if (!eventDiv) return;               // optioneel, maar handig

  // ✅ eerst checken of er data is
  const data = helper.getModel().event_participation_message;
  if (!data || !data.message) {
    console.log("[event-message] geen data -> geen banner");
    return; // stopt hier, er wordt niets toegevoegd
  }

  // Pas hier een banner toevoegen/hergebruiken
  let banner = postEl.querySelector(".gipso-event-message");
  if (!banner) {
    banner = document.createElement("div");
    banner.classList.add("gipso-event-message");
    eventDiv.insertAdjacentElement("afterend", banner);
  }

  banner.className = "gipso-event-message";
  if (data.type) banner.classList.add(data.type);
  banner.innerHTML = data.message;
});





	// 🔑 Nieuw: luisteren naar MessageBus


MessageBus.subscribe("/discourse-event-updates", (payload) => {
  console.log("[event-message] MessageBus payload:", payload);

  // Zoek gewoon het enige banner-element op de pagina
  const banner = document.querySelector(".gipso-event-message");
  if (!banner) {
    console.warn("[event-message] banner element not found in DOM");
    return;
  }

  // Update HTML
  banner.className = "gipso-event-message";
  if (payload.event_participation_message.type) {
     banner.classList.add(payload.event_participation_message.type);
  }
  banner.innerHTML = payload.event_participation_message.message;
  console.log("[event-message] banner content updated");
});





    });
  },
};

