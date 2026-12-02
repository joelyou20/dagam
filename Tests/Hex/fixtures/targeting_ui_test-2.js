(() => {
  const g = Hex.dispatch({ op: "save" }).game;
  g.players[0].planes = Array.from({ length: 6 }, () => hexPlane(HEX_TERRAINS, 0));

  g.players[0].hand = [
    { id: "SA-008", owner: 0, originalOwner: 0, uid: "mind-control", spent: {} },
  ];
})();
