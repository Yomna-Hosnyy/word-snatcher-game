# 👾 WORD SNATCHERS

> **Unscramble it. Type it. Beat the aliens!**

A fast-paced word-unscrambling game written in **8086 assembly** for DOS text mode.
An alien saucer hovers over a sleeping city and fires a magenta tractor beam. The scrambled letters of a word ride the beam **up** toward the saucer. Unscramble the word and type it before the tiles arrive, or the aliens snatch it!

Developed at the **Faculty of Computers and Information Sciences, Mansoura University**.

---

## 🎮 How to Play

1. Press **ENTER** on the title screen to start.
2. A clue and six scrambled letter tiles appear at the bottom of the beam.
3. The tiles rise one row about every 1.6 seconds.
4. Type the correct word before the tiles reach the saucer.
5. You have **90 seconds** in total. Solve as many words as you can.

When the sixth letter is typed, the word is checked automatically. There is no need to press Enter.

## ⌨️ Controls

| Key | Action |
|---|---|
| **A - Z** | Type your answer |
| **SPACE** | Reshuffle the tiles |
| **TAB** | Hint: reveal the next letter (halves the points) |
| **BKSP** | Delete the last letter (hinted letters are locked) |
| **ESC** | Quit the game |

## 🧠 How the Game Works

1. **Pick a word.** A random word is chosen from a list of 16 words, each with a clue. The same word never appears twice in a row.
2. **Shuffle the letters.** The six letters are mixed up randomly. If the shuffle leaves the word unchanged, it shuffles again.
3. **Start the rise.** The tiles begin at the bottom of the tractor beam and rise toward the saucer.
4. **Type the answer.** The word is checked as soon as six letters are entered.
5. **Check the word:**
   - **Correct:** the player earns points and the next word appears.
   - **Wrong:** the combo resets and the typed letters are cleared.
   - **Too slow:** the tiles reach the saucer, the word is *snatched*, the combo resets and the correct word is shown.
6. **Repeat** until the 90 seconds are over.

## 🏆 Scoring

```
Speed points = (row - 5) x 10          (100 points at the bottom, 10 at the top)
Hints        = points are halved for every hint used
Combo bonus  = 10 x correct words in a row
Total        = speed points (after hints) + combo bonus
```

*Example:* a correct word at the start with no hints is worth 100 points. With one hint it is worth 50.

### Ranks

| Score | Rank |
|---|---|
| below 100 | Rookie |
| 100 - 299 | Sky Scout |
| 300 - 599 | Alien Hunter |
| 600 and above | Galaxy Master |

The game also keeps your **best score** during the session.

## 🖥️ Screens

- **Title screen:** the saucer, the how-to-play box and the start prompt.
- **Game screen:** score, combo and time bar at the top, the tractor beam with the rising tiles, RISK gauges on both sides, and the answer slots and clue at the bottom.
- **Game over screen:** final score, best score, rank, and the option to play again (**R**) or exit (**ESC**).

## 🛠️ Technical Notes

- **Language:** 8086 assembly (TASM / MASM compatible), small memory model, DOS `.exe`
- **Display:** 80x25 colour text mode, written directly to video memory at `B800h`
- **Timing:** BIOS clock (`INT 1Ah`), about 18.2 ticks per second
- **Keyboard:** BIOS (`INT 16h`) and DOS (`INT 21h`)
- **Random numbers:** linear congruential generator, seeded from the BIOS clock
- **Shuffling:** Fisher-Yates algorithm
- **Sound:** PC speaker beeps for correct, wrong and snatched words

## ▶️ Build and Run

With **TASM**:

```
tasm snatch6.asm
tlink snatch6.obj
snatch6.exe
```

With **MASM**:

```
ml /c snatch6.asm
link snatch6.obj
snatch6.exe
```

Run the program in DOS, DOSBox or an assembler IDE such as GUI Turbo Assembler.

## 👥 Team

| Name |
|---|
| Yomna Ahmed Hosny |
| *(add team member)* |
| *(add team member)* |
| *(add team member)* |
