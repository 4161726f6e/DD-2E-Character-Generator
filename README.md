# D&D 2E Character Generator

Dependency: ReportLab is required for PDF printing. 

2E_character_generator.py is a Python script which creates a playable D&D Second Edition character. Character creation rules are based off of the D&D 2E Player's Handbook.

Usage: python 2E_character_generator.py -c <class> -r <race> -l <level> -n <number> -o <output> -s <seed> -k <share code>
       -o pdf: Print to PDF (default)    con: Print to console    json: Print JSON

Calling 2E_character_generator.py with no arguments will generate 1 random level 1 character.

Specify the desired character class with -c, the desired race with -r, the desired level with -l. The maximum level is 20.
  Example: 2E_character_generator.py -c Fighter -r Dwarf -l 12

Additionally, you can specify how many characters to create with -n and specify whether the created character information should be printed to PDF, the terminal console, or JSON. If -o is not used, the default is to print a PDF character sheet for each character.

Every character has a seed, printed on the console and added to the PDF file name. Run with -s <seed> to roll the same character again; with -n, the seeds count up from the one you give.
  Example: 2E_character_generator.py -o con -s 1234 -l 5

The console output also gives each character a share code, such as 2E-04CV-8TMJ-45GM-HB4S-M8. It holds the whole request (seed, level, the race and class asked for, and any locks), so -k <code> or the iPhone app rebuilds the identical character from it. share_codes.py reads and writes the codes; the Swift package writes the same ones. A code made with different rules files or name lists still works, with a note that the character may differ.
  Example: 2E_character_generator.py -o con -k 2E-04CV-8TMJ-45GM-HB4S-M8

Demihumans stop at their racial level limit (a level 20 dwarf fighter is level 15). Multiclass characters split their experience, so an elf Fighter/Mage at level 10 is a 9th-level fighter and a 10th-level mage.

The rules tables (ability scores, races, classes, hit dice, THAC0, saving throws, spell slots and more) live in the rules/ folder as JSON, read by rules_engine.py. See rules/README.md for the format and the seeded dice.

Tests: python -m pytest tests. tests/corpus/characters.json holds seeded characters with every expected value; rebuild it with python tests/make_corpus.py only when a rules change is meant to change characters. tests/corpus/share_codes.json holds share codes both engines must agree on; rebuild it with python tests/make_share_codes.py after any change to the rules files or name lists.

Swift: the same rules run in a Swift package (Package.swift, sources in swift/), the core of a planned iPhone app. It reproduces every corpus character exactly; run swift test. See swift/README.md.

iPhone app: ios/PartyRoller.xcodeproj (working name Party Roller) rolls a party of 1 to 8 characters and shows each one's full sheet, with field locks and re-rolls. Characters can be saved to a roster with notes, exported as a PDF character sheet and shared by code. Open it in Xcode 16 or later; see ios/README.md.

Character names are randomly chosen from male_names.txt and female_names.txt. These can be edited to fit your campaign, just keep one name per line. Gender is randomly assigned (binary is assumed).

Wizard and Priest spells are randomly chosen according to class restrictions from the files priest_spells.csv and wizard_spells.csv. These files list each spell's name and game statistics (level, school, sphere, range, components, duration, casting time, area of effect and saving throw); see the Player's Handbook for what each spell does. Spells named after Wizards of the Coast characters use generic names, following the 5th Edition System Reference Document (Tenser's Floating Disc is Floating Disk, Bigby's Clenched Fist is Clenched Fist).

Class-specific data generation is handled through priest.py, rogue.py, warrior.py, and wizard.py. Non-weapon proficiencies are selected through nonWeaponProfs.py.

Allowed Races:
  Human
  Elf
  Half-Elf
  Dwarf
  Halfling
  Gnome
  Half-Orc

Allowed Classes:
  Fighter
  Ranger
  Paladin
  Wizard (Randomized Specialization)
  Mage
  Illusionist
  Priest (Randomized Mythos)
  Cleric
  Druid
  Thief
  Bard

Allowed Demihuman Multiclass:
  Fighter/Thief
  Fighter/Cleric
  Fighter/Druid
  Fighter/Mage
  Fighter/Illusionist
  Fighter/Mage/Cleric
  Fighter/Mage/Druid
  Fighter/Mage/Thief
  Cleric/Illusionist
  Cleric/Mage
  Cleric/Thief
  Cleric/Ranger
  Illusionist/Thief
  Mage/Thief
  Druid/Mage

Race/Class Combinations:
  Half-Orcs are allowed to be:
    Fighter
    Wizard
    Mage
    Illusionist
    Priest
    Cleric
    Thief
    Fighter/Thief
    Fighter/Cleric
    Fighter/Mage
    
  See 2E rules for other race/class restrictions

License: the code is released under the MIT License (see LICENSE). This project is not affiliated with or endorsed by Wizards of the Coast. Advanced Dungeons & Dragons is a trademark of Wizards of the Coast LLC.
