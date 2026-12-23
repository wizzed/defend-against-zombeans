# Design patterns

What makes Defend against Zombeans feel loose, written so another game can borrow it. Each one: the idea, where it lives here, what it costs.

## The player always has a hand in it

1. **One dial for danger.** The Siren goes up and down at any time. More danger, more money. The player sets the pace, not the wave list. `siren_controller.gd`
2. **Risk has a place on the map.** The nearer you stand to the portal, the faster they come and the better it pays. Greed is a walk, not a menu. `horde_manager.gd`, `ring_director.gd`
3. **A way out, with a price.** The emergency stop ends the pressure now and costs income. People take risks when there is a brake. `siren_controller.gd`
4. **Hands beat idling, idling still wins.** Automation finishes a game by itself; playing well finishes it sooner. `docs/AUTOMATION.md`
5. **The player calls the boss.** The count stops at a milestone until someone rings. The hard moment starts when they feel ready, or think they do. `boss_manager.gd`

## The enemy answers

6. **They want something nearby.** Player first, then whatever stands in the way, nearest first. Moving yourself moves the fight. `horde_manager.gd`
7. **Speed is a curve.** 150% at their gate, easing to normal at yours. One number a zombie would look like a conveyor belt.
8. **States, not only health.** Asleep, awake, hunting, stunned, burning, slowed. The player causes the change and sees it.
9. **Bosses change the rules while they live.** Everything else stops, the boss shows each blow before it lands, the second phase asks for more. `scripts/boss/`

## No two runs alike

10. **Pick one of a few cards.** A small rule change, not a bigger number: every 6th kill explodes, burning zombies light their neighbours. `data/boons.json`
11. **Effects that set off effects.** Fire + cold = thermal shock. Chains are what people tell their friends about.
12. **Something to go and get.** Side goals appear out on the map, with a clock and a reward. `objectives.gd`

## It feels heavy

13. **Every hit moves something.** Push, flinch, blink, sized by how much it hurt. Small hits small, big hits big.
14. **Save the big moments.** Slow motion and camera moves come a few times a game. Used all the time they are noise. `scripts/world/moment.gd`
15. **Power curve with a payoff.** Tight early, stomping late. After an hour of work the player should get to flatten things. `docs/BALANCE.md`

## Menus that feel alive

16. **One spring for everything.** Hover, press, open and close all run on the same spring and overshoot a little. A press moves the plate 7 px or so, not 1. `UI.spring`, `UI.pop`, `scripts/ui/tin_button.gd`
17. **Nothing is perfectly straight.** Corners are nudged by hand, each button leans about a degree on hover, no two plates have the same seed. `UI.tin`
18. **Colour says what matters.** One red button a screen, one gold, the rest cream. The eye knows where to go before it reads.
19. **The screen is an object.** The Siren console is a radio with a dial you turn, not a form with a slider. `siren_console.gd`
20. **The game stays visible.** Menus stand in front of the living village, at full colour. `diorama.gd`
21. **Different jobs, different shapes.** Length cards, a dial, a score sheet. If every screen is a grid of equal boxes, every screen feels the same.

## How to check it

- Play with the hands off the keys for two minutes. If nothing is lost by that, there is not enough to do.
- Play the same level three times. If the third looks like the first, there are not enough choices.
- A bot at three skill levels plays whole games. The gap between them is how much playing well matters.
