/* Temporary migration oracle. Generated fixtures are consumed without JavaScript by Godot. */
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const root = path.resolve(__dirname, "../..");
const context = { console };
vm.createContext(context);
for (const name of [
  "battle",
  "alchemy-training",
  "item-expansion",
  "town-expansion",
  "shore-expansion",
]) {
  vm.runInContext(
    fs.readFileSync(path.join(root, "Resources/Hex/Engine", name + ".js"), "utf8"),
    context,
  );
}
context.definitions = JSON.parse(
  fs.readFileSync(path.join(root, "Resources/Alchemy/catalog.json")),
).cards;
context.starter = JSON.parse(
  fs.readFileSync(path.join(root, "Resources/Hex/item_starter_deck.json")),
);
vm.runInContext("HexAlchemy.install(definitions, starter)", context);

const output = path.join(root, "Tests/Hex/Native/fixtures");
fs.mkdirSync(output, { recursive: true });
const read = (expression) =>
  JSON.parse(vm.runInContext("JSON.stringify(" + expression + ")", context));
const write = (name, data) =>
  fs.writeFileSync(path.join(output, name), JSON.stringify(data) + "\n");

const openings = [];
for (const seed of [0, 1, 42, 1337, 4294967295]) {
  context.seed = seed;
  vm.runInContext('Hex.dispatch({op: "new", seed})', context);
  openings.push({ seed, game: read('Hex.dispatch({op:"save"}).game') });
}
write("seeded_openings.json", openings);
write("catalog.json", read('Hex.dispatch({op:"catalog"}).cards'));

vm.runInContext(
  `
globalThis.cases = [];
function fresh() {
  const g = hexNewGame(Hex.starter, Hex.starter, 67, {context: {alchemy:true}});
  Object.assign(g, {turn:5, phase:"combat", active:0, winner:null, choice:null, stack:[], tasks:[], attacks:[]});
  for (const p of g.players) Object.assign(p, {
    hand:[], deck:[], discard:[], exile:[], board:Array(6).fill(null),
    artifacts:[null,null], turns:3, losses:0
  });
  return g;
}
function instance(g, key, side=0) {
  return {id:HexItemContent.cardId(key), uid:"native-"+ ++g.serial, owner:side, originalOwner:side, spent:{}};
}
function unit(g, key, side=0, slot=0) {
  const c=instance(g,key,side), d=hexDef(c);
  Object.assign(c,{slot,hp:d.hp,maxHp:d.hp,shield:0,mods:[],attackBonus:0,playedTurn:0,playedOwnerTurn:0});
  g.players[side].board[slot]=c;
  return c;
}
function trinket(g,key,side=0,slot=0) {
  const c=instance(g,key,side);
  g.players[side].artifacts[slot]=c;
  return c;
}
function capture(label,g) {
  hexRefresh(g);
  const units=hexAll(g).map(c=>({
    uid:c.uid,stats:hexStats(g,c),ready:hexReady(g,c),
    targets:hexLegalTargets(g,c).map(t=>t.uid),
    ward:hexWardRemaining(c),
    sleep:Math.max(0,Math.min(2,(c.itemSleep?.until??-1)-g.players[c.owner].turns+1)),
    types:hexTypes(c),
    keywords:Object.fromEntries(["sprint","inanimate","aerial","ranged","stalwart","reflect","ambush","resilient","ward"].map(k=>[k,hexRuntimeKeyword(g,c,k)]))
  }));
  cases.push({label,game:JSON.parse(JSON.stringify(g)),units});
}
for (const definition of definitions.filter(c=>c.card_type==="Unit")) {
  const g=fresh(),c=unit(g,definition.battle_behavior);
  unit(g,"carp",1,0);
  unit(g,"crow",1,3);
  capture("base-"+definition.id,g);
  c.mods=[{attack:-7,maxHp:-1,until:5},{attack:50,maxHp:50,until:4}];
  c.attackBonus=1;
  c.scars=1;
  c.grants=[{id:"stalwart",value:2,until:5},{id:"ranged",value:1,until:5}];
  c.itemSleep={until:4};
  c.wardRemaining=2;
  c.summoned=true;
  capture("modified-"+definition.id,g);
}
{
 const g=fresh();
 unit(g,"birch",0,0);
 const c=unit(g,"lily-sprite",0,3);
 unit(g,"lily",0,1);
 unit(g,"lily",1,0);
 c.eq=instance(g,"mattock"); c.itemGear=[instance(g,"mattock")];
 c.mods=[{attack:-20,until:5}];
 c.grants=[{id:"stalwart",value:4,until:5}];
 capture("friendly-auras-clamp",g);
 g.players[0].board[0]=null;
 capture("stalwart-after-clamp",g);
}
{
 const g=fresh(),c=unit(g,"lobster"),enemy=unit(g,"squirrel",1,0);
 trinket(g,"oyster");
 g.field=instance(g,"bramble"); c.shield=2;
 capture("shared-bramble-friendly-oyster",g);
 g.field=instance(g,"tall-grass");
 capture("shared-ambush",g);
 g.field=instance(g,"soil");
 unit(g,"butterfly",1,1);
 capture("shared-soil",g);
 c.shield=0; enemy.invisibleUntil=100; c.grants=[{id:"ranged",value:1,until:5}];
 capture("invisible",g);
}
{
 const g=fresh(),c=unit(g,"crow"),back=unit(g,"frog",1,3);
 unit(g,"oak",1,0);
 unit(g,"orb-weaver",1,1);
 unit(g,"squirrel",0,1);
 capture("aerial-protector",g);
 g.players[0].discard=[instance(g,"carp"),instance(g,"butterfly"),instance(g,"rock")];
 back.tauntUntil=5;
 capture("aerial-taunt-and-crow",g);
 c.slot=1; g.players[0].board[0]=null; g.players[0].board[1]=c;
 capture("webbed-aerial-lane",g);
}
{
 const g=fresh(),c=unit(g,"squirrel");
 c.playedTurn=5;
 capture("sprint-ready",g);
 g.attacks=[{attacker:c.uid,target:"none"}];
 capture("already-attacked",g);
 g.attacks=[]; c.stunUntil=5;
 capture("stunned",g);
 g.turn=6; g.active=1;
 capture("inactive",g);
}
`,
  context,
);
write("read_rules.json", read("cases"));
console.log(
  "Native reference fixtures: seeded setup, 79 definitions, " +
    read("cases.length") +
    " rules scenarios",
);

const flowCases = [];
for (const seed of [0, 1, 42, 1337, 4294967295]) {
  for (const redraw of [false, true]) {
    context.seed = seed;
    vm.runInContext('Hex.dispatch({op:"new",seed})', context);
    const entry = {
      label: "seed-" + seed + (redraw ? "-mulligan" : "-keep"),
      initial: read('Hex.dispatch({op:"save"}).game'),
      steps: [],
    };
    const commands = [
      { op: "first", side: 0 },
      { op: "coin", call: "invalid" },
      { op: "coin", call: "heads" },
      { op: "coin", call: "tails" },
    ];
    for (const command of commands) {
      context.command = command;
      const result = read("Hex.dispatch(command)");
      entry.steps.push({ command, ok: result.ok, game: read('Hex.dispatch({op:"save"}).game') });
    }
    const winner = read('Hex.dispatch({op:"save"}).game.coin.winner');
    for (const command of [
      { op: "first", side: winner },
      { op: redraw ? "mulligan" : "keep" },
      { op: "keep" },
      { op: "mulligan" },
      { op: "concede" },
      { op: "concede" },
    ]) {
      context.command = command;
      const result = read("Hex.dispatch(command)");
      entry.steps.push({ command, ok: result.ok, game: read('Hex.dispatch({op:"save"}).game') });
    }
    flowCases.push(entry);
  }
}
write("opening_flow.json", flowCases);

vm.runInContext(
  `
globalThis.damageCases=[];
const visibleFields=["uid","id","owner","originalOwner","slot","hp","maxHp","shield","attackBonus","mods","spent","summoned","itemRecycled","wardRemaining","townWardGear","itemSleep","grants","scars","stunUntil","eq","itemGear","itemStacks","shoreMark","shoreMarkPending","sacrificeAtEnd","itemFlowerCount","townCatnipDue","townCountedTurn","itemGarbageTurn","shoreUsed","burn","reflectUntil","tauntUntil","noShieldUntil","tempShield","tempShieldUntil","invisibleUntil","lastSource"];
function projectCard(c) {
 if(!c) return null;
 const result={};
 for(const key of visibleFields) if(c[key]!==undefined) result[key]=c[key];
 if(c.eq) result.eq=projectCard(c.eq);
 if(c.itemGear) result.itemGear=c.itemGear.map(projectCard);
 return result;
}
function project(g) {
 return {
  phase:g.phase,winner:g.winner,active:g.active,turn:g.turn,seed:g.seed,serial:g.serial,
  pressurePlates:g.itemPlates||[[],[]],lilyPads:g.shoreLilyPads||[[],[]],townSpells:g.townSpells||null,
  players:g.players.map(p=>({
   hand:p.hand.map(projectCard),deck:p.deck.map(projectCard),
   board:p.board.map(projectCard),artifacts:p.artifacts.map(projectCard),
   discard:p.discard.map(projectCard),exile:(p.exile||[]).map(projectCard),
   losses:p.losses,exposure:p.exposure,turns:p.turns
  })),
  fx:g.fx,log:g.log,
  choice:g.choice?{player:g.choice.player,label:g.choice.label,required:g.choice.required,options:g.choice.options.map(o=>{
   const t=o.task||o;
   return {label:o.label,preview:o.preview??null,kind:t.kind,op:t.op??null,target:t.target??t.uid??t.take??t.discard??null,slot:t.slot??null};
  })}:null,
  tasks:g.tasks.map(t=>t.kind),stack:g.stack.map(f=>({event:f.event,priority:f.priority,passes:f.passes}))
 };
}
function refAction(g,c) {
 const target=hexFind(g,c.target);
 switch(c.op) {
  case "shield": hexShield(g,target,c.amount); return true;
  case "heal": hexHeal(g,target,c.amount); return true;
  case "buff": hexBuff(g,target,c.amount,c.until??g.turn); return true;
  case "stun": hexStun(g,target); return true;
  case "clean": HexAlchemy.clean(g,target); return true;
  case "affect": return hexAffect(g,c.owner,target,()=>hexBuff(g,target,-1),true,c.source,c.harmful);
  case "damage": hexDamage(g,c.hits); return true;
  case "ability": return hexAbilityDamage(g,c.owner,c.target,c.amount,c.source,{special:true});
  case "return": hexReturn(g,target); return true;
  case "destroy": target.hp=0; hexDeaths(g,c.noLoss?[target.uid]:[]); return true;
  case "refresh": hexRefresh(g); return true;
  case "removeGear": target.eq=null; hexRefresh(g); return true;
  case "attack": return hexDeclare(g,c.owner,c.attacker,c.target);
  case "next": return hexNext(g,c.owner);
  case "swap": return hexSwap(g,c.owner,c.first,c.second);
 }
 throw Error("Missing native reference action "+c.op);
}
function damageCase(label,g,commands) {
 const entry={label,initial:JSON.parse(JSON.stringify(g)),steps:[]};
 for(const command of commands) {
  const accepted=refAction(g,command);
  entry.steps.push({command,accepted,expected:JSON.parse(JSON.stringify(project(g)))});
 }
 damageCases.push(entry);
}
{
 const g=fresh(),c=unit(g,"lobster"),s=instance(g,"rock",1);
 hexRefresh(g); c.hp=2; c.shield=3;
 damageCase("shield-heal-buff-clean",g,[
  {op:"damage",hits:[{target:c.uid,amount:2,source:s}]},
  {op:"heal",target:c.uid,amount:50},
  {op:"buff",target:c.uid,amount:-4},
  {op:"stun",target:c.uid},
  {op:"clean",target:c.uid}
 ]);
}
{
 const g=fresh(),c=unit(g,"blue-lobster"),s=instance(g,"rock",1);
 c.eq=instance(g,"snailshell-necklace"); hexRefresh(g);
 damageCase("ward-gear-charges",g,[
  {op:"ability",owner:1,target:c.uid,amount:1,source:s},
  {op:"ability",owner:1,target:c.uid,amount:1,source:s},
  {op:"removeGear",target:c.uid},
  {op:"ability",owner:1,target:c.uid,amount:1,source:s},
  {op:"ability",owner:1,target:c.uid,amount:1,source:s}
 ]);
}
{
 const g=fresh(),c=unit(g,"carp"),s=instance(g,"rock",1);
 c.shield=2; c.itemSleep={until:6}; hexRefresh(g);
 damageCase("shield-does-not-wake-sleep",g,[
  {op:"damage",hits:[{target:c.uid,amount:1,source:s}]},
  {op:"damage",hits:[{target:c.uid,amount:1,source:s,ignoreShield:true}]}
 ]);
}
{
 const g=fresh(),c=unit(g,"squirrel"),s=unit(g,"carp",1);
 g.field=instance(g,"bramble");c.shield=2;hexRefresh(g);
 damageCase("reflection",g,[{op:"damage",hits:[{target:c.uid,amount:2,source:{...s}}]}]);
}
{
 const g=fresh(),c=unit(g,"lobster"),s=instance(g,"rock",1);
 trinket(g,"oyster");hexRefresh(g);
 damageCase("resilient-once",g,[
  {op:"damage",hits:[{target:c.uid,amount:20,source:s}]},
  {op:"damage",hits:[{target:c.uid,amount:20,source:s}]}
 ]);
}
{
 const g=fresh(),c=unit(g,"squirrel"),e=unit(g,"squirrel",1);
 g.players[0].losses=5;g.players[1].losses=5;hexRefresh(g);
 damageCase("simultaneous-final-loss-draw",g,[{op:"damage",hits:[
  {target:c.uid,amount:10,source:{...e},combat:true},
  {target:e.uid,amount:10,source:{...c},combat:true}
 ]}]);
}
for(const mode of ["summon","recycled","stolen","expendable","no-loss"]) {
 const g=fresh(),c=unit(g,mode==="expendable"?"black-fly":"squirrel");
 if(mode==="summon") c.summoned=true;
 if(mode==="recycled") c.itemRecycled=true;
 if(mode==="stolen") {c.originalOwner=1;c.control={owner:1,slot:0,until:99};}
 c.eq=instance(g,"mattock",1);c.itemGear=[instance(g,"wooden-stool")];hexRefresh(g);
 damageCase("death-"+mode,g,[{op:"destroy",target:c.uid,noLoss:mode==="no-loss"}]);
}
for(const mode of ["normal","summon","recycled","stolen"]) {
 const g=fresh(),c=unit(g,"squirrel");
 if(mode==="summon") c.summoned=true;
 if(mode==="recycled") c.itemRecycled=true;
 if(mode==="stolen") {c.originalOwner=1;c.control={owner:1,slot:0,until:99};}
 c.eq=instance(g,"mattock",1);c.spent.resilient=true;hexRefresh(g);
 damageCase("return-"+mode,g,[{op:"return",target:c.uid}]);
}
{
 const g=fresh(),c=unit(g,"lobster"),b=unit(g,"carp",0,3),s=instance(g,"rock",1);
 c.eq=instance(g,"saddle");hexRefresh(g);
 damageCase("saddle-round-down",g,[{op:"damage",hits:[{target:c.uid,amount:3,source:s}]}]);
}
{
 const g=fresh(),c=unit(g,"squirrel"),e=unit(g,"lobster",1);
 hexRefresh(g);
 damageCase("declare-and-strike",g,[{op:"attack",owner:0,attacker:c.uid,target:e.uid}]);
}
{
 const g=fresh(),c=unit(g,"carp"),e=unit(g,"lobster",1);
 g.field=instance(g,"thicket");hexRefresh(g);
 damageCase("thicket-combat",g,[{op:"attack",owner:0,attacker:c.uid,target:e.uid}]);
}
{
 const g=fresh(),c=unit(g,"carp"),e=unit(g,"squirrel",1);
 c.invisibleUntil=99;hexRefresh(g);
 damageCase("untargeted-ward-path",g,[{op:"damage",hits:[{target:c.uid,amount:1,source:{...e},untargeted:true}]}]);
}
{
 const g=fresh(),c=unit(g,"chicken");
 unit(g,"rooster",0,1);hexRefresh(g);
 damageCase("rooster-stun-immunity",g,[{op:"stun",target:c.uid}]);
}
for(let seed=1;seed<=48;seed++) {
 const g=fresh(); g.seed=seed*7919;
 const choices=["squirrel","carp","lobster","blue-lobster"];
 const all=[];
 for(let side=0;side<2;side++) for(const slot of [0,3]) {
  const c=unit(g,choices[Math.floor(hexRand(g)*choices.length)],side,slot);
  c.shield=Math.floor(hexRand(g)*4);
  if(hexRand(g)<.3) c.grants=[{id:"resilient",value:1,until:99}];
  all.push(c);
 }
 if(seed%3===0) g.field=instance(g,"bramble");
 if(seed%3===1) g.field=instance(g,"thicket");
 if(seed%5===0) all[0].eq=instance(g,"saddle");
 hexRefresh(g);
 const hits=all.map((c,index)=>({target:c.uid,amount:Math.floor(hexRand(g)*8),source:{...all[(index+2)%4]},combat:seed%2===0}));
 damageCase("seeded-damage-"+seed,g,[{op:"damage",hits}]);
}
`,
  context,
);
write("damage_lifecycle.json", read("damageCases"));
console.log("Native damage/lifecycle reference scenarios: " + read("damageCases.length"));

for (const name of ["battle_profile", "expansion_profile", "town_profile", "shore_profile"]) {
  vm.runInContext(fs.readFileSync(path.join(root, "Tests/Alchemy", name + ".js"), "utf8"), context);
}
vm.runInContext(
  `
globalThis.ruleTraces=[];
let traceDepth=0;
let tracePack="";
const tracedNames=["hexRefresh","hexEntry","hexDraw","hexExecute","hexExecuteTask","hexChoose","hexPass","hexPlay","hexActivate","hexPump","hexReturn","hexDamage","hexNext","hexSwap","hexStun","hexStartEffect","hexAbilityDamage","hexDeaths"];
for(const name of ["hexNewGame",...tracedNames]) {
 const original=globalThis[name];
 globalThis[name]=function(g,...args) {
  const capture=traceDepth===0 && name!=="hexNewGame" && g?.players?.length===2 && g.context?.alchemy;
  const initial=capture?JSON.parse(JSON.stringify(g)):null;
  const recordedArgs=capture?JSON.parse(JSON.stringify(args)):null;
  traceDepth++;
  let result;
  try {result=original(g,...args);} finally {traceDepth--;}
  if(capture) ruleTraces.push({
   label:tracePack+"/"+ruleTraces.length+"/"+name,action:name,args:recordedArgs,initial,
   accepted:typeof result==="boolean"?result:null,
   expected:JSON.parse(JSON.stringify(project(g)))
  });
  return result;
 };
}
tracePack="meadow";
AlchemyBattleTests.regressions();
tracePack="expansion";
ItemExpansionTests.regressions();
tracePack="town";
TownCardTests.regressions();
tracePack="shore";
ShoreCardTests.regressions();
`,
  context,
);
write("card_traces.json", read("ruleTraces"));
console.log("Native card behavior traces: " + read("ruleTraces.length"));

vm.runInContext(`
globalThis.aiQueries=ruleTraces.map(trace=>{
 const g=JSON.parse(JSON.stringify(trace.initial));
 const cards=hexAll(g).concat(...g.players.map(p=>p.hand));
 return {
  label:trace.label,game:g,
  values:[hexAscendedValue(g,0),hexAscendedValue(g,1)],
  cards:cards.map(c=>({uid:c.uid,value:hexBotCardValue(g,c)})),
  choices:(g.choice?.options||[]).map(o=>hexBotChoiceScore(g,o)),
  active:[0,1].map(p=>hexActiveOptions(g,p).map(o=>hexBotChoiceScore(g,o))),
  candidates:[0,1].map(p=>hexAscendedActions(g,p))
 };
});
`, context);
write("ai_queries.json", read("aiQueries"));
console.log("Native AI query scenarios: "+read("aiQueries.length"));

vm.runInContext(`
traceDepth++;
globalThis.publicViews=ruleTraces.slice().map(trace=>{
 const input=JSON.parse(JSON.stringify(trace.initial));
 input.context.playerDeck=[...Hex.starter];
 const loaded=Hex.dispatch({op:"load",game:input});
 return {label:trace.label,game:JSON.parse(JSON.stringify(Hex.dispatch({op:"save"}).game)),state:loaded.state};
});
traceDepth--;
`,context);
write("public_views.json",read("publicViews"));
console.log("Native public view scenarios: "+read("publicViews.length"));
