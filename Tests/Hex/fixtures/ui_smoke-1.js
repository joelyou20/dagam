(() => {
  const g = Hex.dispatch({ op: "save" }).game,
    player = g.players[0];

  player.planes = Array.from({ length: 6 }, () => hexPlane(HEX_TERRAINS, 0));
  if (!player.hand.some((c) => hexType(c, "Creature"))) {
    const index = player.deck.findIndex((c) => hexType(c, "Creature"));
    if (index < 0) return "No creature available in fixture deck";
    player.hand.push(player.deck.splice(index, 1)[0]);
  }
  return "ready";
})();
