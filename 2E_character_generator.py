#######################################
# AD&D 2nd Edition                    #
# Random Character Generator          #
#                                     #
# Creates random AD&D 2e characters   #
#  according to allowed class per     #
#  race. Multiclass is available.     #
#  Dual-class is not implemented.     #
#                                     #
# The rules live in rules/*.json and  #
#  rules_engine.py; this file prints  #
#  the character to the console, a    #
#  PDF sheet, or JSON.                #
#######################################

import random, sys, getopt, os, json
from wizard import *
from warrior import *
from priest import *
from rogue import *
from nonWeaponProfs import *
import rules_engine
import share_codes
from rules_engine import RulesError

charRace = list(rules_engine.RACE_DATA['order'])
charClass = list(rules_engine.COMBINATIONS)
WEAPONS = rules_engine.EQUIPMENT['weapon_lists']

#--------------------------------------
# Randomly pick n different items
#--------------------------------------
def pickDistinct(items, count):
    picks = []
    count = min(count, len(items))
    while count > 0:
        pick = random.choice(items)
        if pick not in picks:   # Don't pick already picked weapon
            picks.append(pick)
            count -= 1
    return picks

#--------------------------------------
# Randomly select weapon profs for
#  priests of a certain mythos
#--------------------------------------
def P_selectWP(my_weapons, wprofs):
    return pickDistinct(my_weapons, wprofs)

#--------------------------------------
# Randomly select weapon profs
#--------------------------------------
def selectWP(my_class, wprofs):
    weapon_list = rules_engine.COMBINATIONS[my_class]['weapons']
    if my_class == 'Fighter':   # Fighter weapon specialization
        return F_selectWP(WEAPONS['all'], wprofs)
    return pickDistinct(WEAPONS[weapon_list], wprofs)

#--------------------------------------
# Returns special abilities associated
#  with the character race
#--------------------------------------
def specialRace(my_race):
    return rules_engine.RACES[my_race]['special_abilities'] or ['None']

#--------------------------------------
# Ability score attributes in the
#  order the sheets print them
#--------------------------------------
def abilityAttributes(char):
    m = char['ability_modifiers']
    str_att = [m['STR'][k] for k in ['hit_probability','damage_adjustment','weight_allowance','maximum_press','open_doors','bend_bars_lift_gates']]
    dex_att = [m['DEX'][k] for k in ['reaction_adjustment','missile_attack_adjustment','defensive_adjustment']]
    con_att = [m['CON'][k] for k in ['hit_point_adjustment','system_shock','resurrection_survival']]
    int_att = [m['INT'][k] for k in ['languages','max_spell_level','chance_to_learn_spell','max_spells_per_level','illusion_immunity']]
    wis_att = [m['WIS'][k] for k in ['magical_defense_adjustment','bonus_spells','spell_failure']]
    cha_att = [m['CHA'][k] for k in ['max_henchmen','loyalty_base','reaction_adjustment']]
    return str_att, dex_att, con_att, int_att, wis_att, cha_att

def scoreList(char):
    return [char['abilities'][a] for a in rules_engine.ABILITIES]

def savesList(char):
    return [char['saving_throws'][s] for s in rules_engine.SAVES]

def levelText(char):
    return '/'.join(str(v) for v in char['levels'].values())

#--------------------------------------
# Print out character ability scores
#--------------------------------------
def printScores(char):
    scores = scoreList(char)
    xSTR = char['exceptional_strength']
    str_att, dex_att, con_att, int_att, wis_att, cha_att = abilityAttributes(char)

    # Print strength modifier if exceptional
    if xSTR != 0:   # Exceptional STR
        print('STR | '+str(scores[0]) + '/' + str(xSTR).zfill(2) + ' | Hit Prob: ' + str(str_att[0])\
            +' | Dmg Adj: ' + str(str_att[1]) + ' | Wgt Allow: ' + str(str_att[2]) + ' | Max Press: ' + str(str_att[3])\
                +' | Op Drs: ' + str(str_att[4])+ ' | BB/LG: ' + str(str_att[5])+ '%')
    else:
        print('STR | '+str(scores[0])+ ' | Hit Prob: ' + str(str_att[0])\
            +' | Dmg Adj: ' + str(str_att[1]) + ' | Wgt Allow: ' + str(str_att[2]) + ' | Max Press: ' + str(str_att[3])\
                +' | Op Drs: ' + str(str_att[4])+ ' | BB/LG: ' + str(str_att[5])+ '%')
    print('DEX | '+str(scores[1])+ ' | Rctn Adj: ' + str(dex_att[0])\
            +' | Missile Att Adj: ' + str(dex_att[1]) + ' | Def Adj: ' + str(dex_att[2]))
    print('CON | '+str(scores[2])+ ' | HP Adj: ' + str(con_att[0])\
            +' | Sys Shock: ' + str(con_att[1]) + '% | Res Survival: ' + str(con_att[2])+'%')
    print('INT | '+str(scores[3])+ ' | # Lang: ' + str(int_att[0])\
            +' | Spell Lvl: ' + str(int_att[1]) + 'th | Chance Lrn Spl: ' + str(int_att[2])+'% | Max # Spl/Lvl ' + \
                str(int_att[3]) + ' | Ill Imnty: ' + str(int_att[4]))
    print('WIS | '+str(scores[4])+ ' | Mag Def Adj: ' + str(wis_att[0])\
            +' | Bonus Spells: ' + str(wis_att[1]) + ' | Chance Spl Fail: ' + str(wis_att[2])+'%')
    print('CHA | '+str(scores[5])+ ' | Max # Hench: ' + str(cha_att[0])\
            +' | Loyalty Base: ' + str(cha_att[1]) + ' | React Adj: ' + str(cha_att[2]))

#--------------------------------------
# Return class-specific character data
#  from the generated character, in
#  the shape the sheets expect. Names
#  like 'Wizard' or 'Cleric' find the
#  character's own wizard or priest
#  class. Followers are rolled here.
#--------------------------------------
def classPart(char, name):
    if name in char['levels']:
        return name
    groups = {'Wizard': 'wizard', 'Mage': 'wizard', 'Illusionist': 'wizard', 'Cleric': 'priest', 'Druid': 'priest', 'Priest': 'priest'}
    for c in char['levels']:
        if rules_engine.group_of(c) == groups.get(name):
            return c
    raise KeyError(name + ' is not one of ' + char['class'])

def classData(char, name):
    part = classPart(char, name)
    my_level = char['levels'][part]
    my_xp = char['experience'][part]
    f = char['class_features'][part]
    group = rules_engine.group_of(part)
    if group == 'wizard':
        s = f['school']
        return my_xp, f['wizard_spell_slots'], [s['specialist'], s['school'], s['opposition']]
    if part in ('Cleric', 'Druid'):
        return my_xp, f['priest_spell_slots'], f['spheres']['major'], f['spheres']['minor']
    if part == 'Priest':
        m = f['mythos']
        return my_xp, f['priest_spell_slots'], m['deity'], m['major_spheres'], m['minor_spheres'], m['granted_power'], m['weapons']
    if part == 'Fighter':
        spec = f['specialist_attacks']
        S_Att_R = list(spec.values()) if spec else ['-'] * 6
        return my_xp, S_Att_R, f['attacks_per_round'], getF_Followers(my_level, 'Fighter')
    if part == 'Paladin':
        return my_xp, f['attacks_per_round'], f['priest_casting_level'], f['priest_spell_slots'], f['spheres']['major'], f['spheres']['minor']
    if part == 'Ranger':
        stealth = [str(f['hide_in_shadows']) + '%', str(f['move_silently']) + '%']
        return my_xp, f['attacks_per_round'], stealth, f['priest_casting_level'], f['priest_spell_slots'], \
            f['spheres']['major'], f['spheres']['minor'], getR_Followers(my_level, 'Ranger')
    if part == 'Thief':
        return my_xp, list(f['thief_skills'].values()), f['backstab_multiplier'], getT_Followers('Thief', my_level)
    # Bard
    return my_xp, list(f['bard_skills'].values()), f['wizard_spell_slots']


#--------------------------------------
# Print class-specific 
#   character data
#--------------------------------------
def printClassData(char):
    my_class = char['class']
    my_race = char['race']
    if my_race != 'Human':
        specialR = specialRace(my_race)
        print('\n------------------------\n' + str(my_race) + ' Abilities:\n')
        for i in range(0,len(specialR)):
            print(specialR[i])      
    
    if 'Fighter' in my_class:
        print('\n------------------------\nFighter Class:\n')
        my_xp, S_Att_R, Att_R, followers = classData(char, 'Fighter')
        print('\nExperience Points: ' + str(my_xp))
        if S_Att_R[0] != '-':
            print('\nSpecialist Attacks/Round:\tMelee\tLight X-bow\tHeavy X-bow\tThrown Dagger\tThrown Dart\tOther Missiles(not bow)')
            print('                         \t' + str(S_Att_R[0]) + '\t' + str(S_Att_R[1]) + '\t\t' + str(S_Att_R[2])\
                + '\t\t' + str(S_Att_R[3]) + '\t\t' + str(S_Att_R[4]) + '\t\t' + str(S_Att_R[5]))
        print('\nNon-Specialist Attacks/Round: ' + str(Att_R))
        print('\nFollowers: ' + str(followers))
    if my_class == 'Paladin':
        print('\n------------------------\nPaladin Class:\n')
        my_xp, Att_R, sLevel, spellsByLevel, my_Gspheres, my_Mspheres = classData(char, my_class)
        print('\nExperience Points: ' + str(my_xp))
        print('\nAttacks/Round: ' + str(Att_R))
        print('\nPriest Spells:\tCasting Level\t1st\t2nd\t3rd\t4th')
        print('              \t' + str(sLevel) + '\t\t' + str(spellsByLevel[0]) + '\t' + str(spellsByLevel[1]) + '\t' + str(spellsByLevel[2])\
            + '\t' + str(spellsByLevel[3]))
    if 'Ranger' in my_class:
        print('\n------------------------\nRanger Class:\n')
        my_xp, Att_R, thief_skills, casting_lvl, priest_spells, my_Gspheres, my_Mspheres, followers = classData(char, 'Ranger')
        print('\nExperience Points: ' + str(my_xp))
        print('\nAttacks/Round: ' + str(Att_R))
        print('\nPriest Spells:\tCasting Level\t1st\t2nd\t3rd')
        print('              \t' + str(casting_lvl) + '\t\t' + str(priest_spells[0]) + '\t' + str(priest_spells[1]) + '\t' + str(priest_spells[2]))
        print('\nHide in Shadows: ' + str(thief_skills[0]))
        print('Move Silently: ' + str(thief_skills[1]))
        print('\nFollowers: ' + str(followers))
    if my_class == 'Wizard' or 'Mage' in my_class:
        print('\n------------------------\nWizard Class:\n')
        my_xp, wspellsByLevel, school = classData(char, 'Wizard')
        print('\nExperience Points: ' + str(my_xp))
        if school[0] != 'Mage':
            print('\nWizard School Specialization: ' + str(school[1]))
            print('Opposition School(s): ' + str(school[2]))
        print('\nWizard Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th\t7th\t8th\t9th')
        print('              \t' + str(wspellsByLevel[0]) + '\t' + str(wspellsByLevel[1]) + '\t' + str(wspellsByLevel[2])\
            + '\t' + str(wspellsByLevel[3]) + '\t' + str(wspellsByLevel[4]) + '\t' + str(wspellsByLevel[5]) + '\t' + str(wspellsByLevel[6])\
            + '\t' + str(wspellsByLevel[7]) + '\t' + str(wspellsByLevel[8]))
    if 'Illusionist' in my_class:
        print('\n------------------------\nWizard Class:\n')
        my_xp, wspellsByLevel, school = classData(char, 'Illusionist')
        print('\nExperience Points: ' + str(my_xp))
        print('\nWizard School Specialization: ' + str(school[1]))
        print('Opposition School(s): ' + str(school[2]))
        print('\nWizard Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th\t7th\t8th\t9th')
        print('              \t' + str(wspellsByLevel[0]) + '\t' + str(wspellsByLevel[1]) + '\t' + str(wspellsByLevel[2])\
            + '\t' + str(wspellsByLevel[3]) + '\t' + str(wspellsByLevel[4]) + '\t' + str(wspellsByLevel[5]) + '\t' + str(wspellsByLevel[6])\
            + '\t' + str(wspellsByLevel[7]) + '\t' + str(wspellsByLevel[8]))
    if 'Cleric' in my_class:
        print('\n------------------------\nCleric Class:\n')
        my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Cleric')
        print('\nExperience Points: ' + str(my_xp))
        print('\nGreater Spheres: ' + str(my_Gspheres))
        print('Minor Spheres: ' + str(my_Mspheres))
        print('\nPriest Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th\t7th')
        print('              \t' + str(pspellsByLevel[0]) + '\t' + str(pspellsByLevel[1]) + '\t' + str(pspellsByLevel[2])\
            + '\t' + str(pspellsByLevel[3]) + '\t' + str(pspellsByLevel[4]) + '\t' + str(pspellsByLevel[5]) + '\t' + str(pspellsByLevel[6]))
    if 'Druid' in my_class:
        print('\n------------------------\nDruid Class:\n')
        my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Druid')
        print('\nExperience Points: ' + str(my_xp))
        print('\nGreater Spheres: ' + str(my_Gspheres))
        print('Minor Spheres: ' + str(my_Mspheres))
        print('\nPriest Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th\t7th')
        print('              \t' + str(pspellsByLevel[0]) + '\t' + str(pspellsByLevel[1]) + '\t' + str(pspellsByLevel[2])\
            + '\t' + str(pspellsByLevel[3]) + '\t' + str(pspellsByLevel[4]) + '\t' + str(pspellsByLevel[5]) + '\t' + str(pspellsByLevel[6]))
    if my_class == 'Priest':
        print('\n------------------------\nPriest Class:\n')
        my_xp, pspellsByLevel, my_deity, my_Gspheres, my_Mspheres, my_Gpower, my_weapons = classData(char, my_class)
        print('\nExperience Points: ' + str(my_xp))
        print('\nDeity: ' + str(my_deity))
        print('\nGranted Power: ' + str(my_Gpower))
        print('\nGreater Spheres: ' + str(my_Gspheres))
        print('Minor Spheres: ' + str(my_Mspheres))
        print('\nPriest Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th\t7th')
        print('              \t' + str(pspellsByLevel[0]) + '\t' + str(pspellsByLevel[1]) + '\t' + str(pspellsByLevel[2])\
            + '\t' + str(pspellsByLevel[3]) + '\t' + str(pspellsByLevel[4]) + '\t' + str(pspellsByLevel[5]) + '\t' + str(pspellsByLevel[6]))
    if 'Thief' in my_class:
        my_xp, my_thief_skills, backstab, followers = classData(char, 'Thief')
        print('\n------------------------\nThief Class:\n')
        print('\nExperience Points: ' + str(my_xp))
        print('\nThief Skills:\tPick Pockets: ' + str(my_thief_skills[0]) + '%\tOpen Locks: ' + str(my_thief_skills[1]) + '%\t\tFind/Remove Traps: '\
            + str(my_thief_skills[2]) + '%\n             \tMove Silently: ' + str(my_thief_skills[3]) + '%\tHide in Shadows: ' + str(my_thief_skills[4])\
            + '%\tDetect Noise: ' + str(my_thief_skills[5]) + '%\n             \tClimb Walls: ' + str(my_thief_skills[6]) + '%\tRead Languages: '\
            + str(my_thief_skills[7]) + '%')
        print('\nBackstab Multiplier: x' + str(backstab))
        print('\nFollowers: ' + str(followers))
    if my_class == 'Bard':
        print('\n------------------------\nBard Class:\n')
        my_xp, my_thief_skills, wspellsByLevel = classData(char, my_class)
        school = ['Mage','General','None']
        print('\nExperience Points: ' + str(my_xp))
        print('\nThief Skills:\tPick Pockets: ' + str(my_thief_skills[0]) + '%\tDetect Noise: ' + str(my_thief_skills[1]) + '%\n             \tClimb Walls: ' + str(my_thief_skills[2]) + '%\tRead Languages: '\
            + str(my_thief_skills[3]) + '%')
        print('\nWizard Spells:\t1st\t2nd\t3rd\t4th\t5th\t6th')
        print('              \t' + str(wspellsByLevel[0]) + '\t' + str(wspellsByLevel[1]) + '\t' + str(wspellsByLevel[2])\
            + '\t' + str(wspellsByLevel[3]) + '\t' + str(wspellsByLevel[4]) + '\t' + str(wspellsByLevel[5]))
    
    # Print Weapon Proficiencies
    my_w_prof = char['weapon_proficiency_slots']

    if my_class == 'Priest':
        my_wprofs = P_selectWP(my_weapons, my_w_prof)
    else:
        my_wprofs = selectWP(my_class, my_w_prof)

    print('\nWeapon Proficiencies:')
    for i in range (0, len(my_wprofs)):
        print(my_wprofs[i]) 

    # Print Nonweapon Proficiencies
    my_nonw_prof = char['nonweapon_proficiency_slots']
    my_nwprofs = selectNWP(my_class, my_nonw_prof)
    print('\nNonweapon Proficiency:\t| Ability Check + Modifier')
    for i in range (0, len(my_nwprofs)):
        print(my_nwprofs[i][0] + '\t\t' + my_nwprofs[i][2] + ' ' + str(my_nwprofs[i][3]))

    print('\n------------------------\nGear:\n')

    print('Armor = ' + char['armor'])
    print('\n')

    if 'Mage' in my_class or 'Illusionist' in my_class or my_class == 'Wizard':
        my_spells = getWizardSpells(my_class, school, wspellsByLevel)
        printWizardSpells(my_class, my_spells)
    elif my_class == 'Bard':
        my_spells = getWizardSpells(my_class, school, wspellsByLevel)
        printWizardSpells(my_class, my_spells)
    
    if 'Cleric' in my_class or 'Druid' in my_class or my_class == 'Priest':
        my_spells = getPriestSpells(pspellsByLevel, my_Gspheres, my_Mspheres, my_class)
        printPriestSpells(my_class, my_spells)
    elif my_class == 'Ranger':
        my_spells = getPriestSpells(priest_spells, my_Gspheres, my_Mspheres, my_class)
        printPriestSpells(my_class, my_spells)
    elif my_class == 'Paladin':
        my_spells = getPriestSpells(spellsByLevel, my_Gspheres, my_Mspheres, my_class)
        printPriestSpells(my_class, my_spells)


#--------------------------------------
# Print character to PDF
#--------------------------------------
def printSheet(char):
    from reportlab.lib.pagesizes import A4
    from reportlab.pdfgen import canvas
    
    my_race = char['race']
    my_class = char['class']
    scores = scoreList(char)
    my_gender = char['gender']
    my_height = char['height_inches']
    my_weight = char['weight_pounds']
    my_age = char['age']
    my_name = char['name']
    my_AL = char['alignment']
    my_hp = char['hit_points']
    thac0 = char['thac0']
    my_st = savesList(char)
    my_armor = char['armor']
    my_AC = char['armor_base_ac']
    file_stem = my_name + '-' + str(char['seed'])   # the seed keeps two Freds apart

    # Find ability score attributes
    str_att, dex_att, con_att, int_att, wis_att, cha_att = abilityAttributes(char)

    my_w_prof = char['weapon_proficiency_slots']

    if my_class == 'Priest':
        my_xp, pspellsByLevel, my_deity, my_Gspheres, my_Mspheres, my_Gpower, my_weapons = classData(char, my_class)

    if my_class == 'Priest':
        my_wprofs = P_selectWP(my_weapons, my_w_prof)
    else:
        my_wprofs = selectWP(my_class, my_w_prof)

    my_nonw_prof = char['nonweapon_proficiency_slots']
    my_nwprofs = selectNWP(my_class, my_nonw_prof)

    # Print character sheets to a directory
    my_dir = '2E_Character_Sheets'
    parent_dir = os.getcwd()
    path = os.path.join(parent_dir, my_dir)
    try:
        os.makedirs(path, exist_ok= True)
    except OSError as error:
        print("Directory '%s' can not be created.\n" % my_dir)

    name2 = os.path.join(path, file_stem)
    canvas = canvas.Canvas(name2 + ".pdf", pagesize=A4)
    canvas.setLineWidth(.3)
    canvas.setFont('Helvetica', 12)

    canvas.drawString(30,750,'Name: ' + my_name)
    canvas.drawString(30,735,'Race: ' + my_race)
    canvas.drawString(30,720,'Class: ' + my_class)
    canvas.drawString(30,705,'Level: ' + levelText(char))
    canvas.drawString(500,750,'Alignment: ' + my_AL)
    canvas.drawString(500,735,'Gender: ' + my_gender)
    canvas.drawString(310,705,'Height: ' + str(my_height) + ' inches | Weight: ' + str(my_weight) + ' lbs | Age: ' + str(my_age) + ' years')

    canvas.line(30,690,580,690)

    canvas.drawString(30,675,'Ability Scores')
    canvas.drawString(30,645,'STR: ')
    canvas.drawString(65,645,str(scores[0]))
    canvas.drawString(30,630,'DEX: ')
    canvas.drawString(65,630,str(scores[1]))
    canvas.drawString(30,615,'CON: ')
    canvas.drawString(65,615,str(scores[2]))
    canvas.drawString(30,600,'INT: ')
    canvas.drawString(65,600,str(scores[3]))
    canvas.drawString(30,585,'WIS: ')
    canvas.drawString(65,585,str(scores[4]))
    canvas.drawString(30,570,'CHA: ')
    canvas.drawString(65,570,str(scores[5]))
    canvas.line(85,655,85,570)
    canvas.setFont('Helvetica', 8)
    canvas.drawString(90,645,'Hit Prob: ' + str(str_att[0]))
    canvas.drawString(90,630,'Rctn Adj: ' + str(dex_att[0]))
    canvas.drawString(90,615,'HP Adj: ' + str(con_att[0]))
    canvas.drawString(90,600,'# Lang: ' + str(int_att[0]))
    canvas.drawString(90,585,'Mag Def Adj: ' + str(wis_att[0]))
    canvas.drawString(90,570,'Max # Hench: ' + str(cha_att[0]))
    canvas.line(155,655,155,570)
    canvas.drawString(160,645,'Dmg Adj: ' + str(str_att[1]))
    canvas.drawString(160,630,'Missile Att Adj: ' + str(dex_att[1]))
    canvas.drawString(160,615,'Sys Shock: ' + str(con_att[1])+ '%')
    canvas.drawString(160,600,'Spell Lvl: ' + str(int_att[1]))
    canvas.drawString(160,585,'Bonus Spells: ' + str(wis_att[1]))
    canvas.drawString(160,570,'Loyalty Base: ' + str(cha_att[1]))
    canvas.line(225,655,225,600)
    canvas.line(225,580,225,570)
    canvas.drawString(230,645,'Wgt Allow: ' + str(str_att[2]))
    canvas.drawString(230,630,'Def Adj: ' + str(dex_att[2]))
    canvas.drawString(230,615,'Res Survival: ' + str(con_att[2])+ '%')
    canvas.drawString(230,600,'Chance Lrn Spl: ' + str(int_att[2]) + '%')
    canvas.drawString(230,570,'React Adj: ' + str(cha_att[2]))
    canvas.line(310,655,310,570)
    canvas.drawString(315,645,'Max Press: ' + str(str_att[3]))
    canvas.drawString(315,600,'Max # Spl/Lvl: ' + str(int_att[3]))
    canvas.drawString(315,585,'Chance Spl Fail: ' + str(wis_att[2]) + '%')
    canvas.line(400,655,400,570)
    canvas.drawString(405,645,'Op Drs: ' + str(str_att[4]))
    canvas.drawString(405,600,'Ill Imnty: ' + str(int_att[4]))
    canvas.line(460,655,460,570)
    canvas.drawString(465,645,'BB/LG: ' + str(str_att[5]) + '%')

    canvas.setFont('Helvetica', 12)
    canvas.line(30,560,580,560)
    canvas.drawString(30,545,'Saving Throws')
    canvas.setFont('Helvetica', 8)
    canvas.drawString(30,530,'Paralyzation, Poison, or Death Magic: ' + str(my_st[0]) + poisonNote(char))
    canvas.drawString(30,520,'Rod, Staff, or Wand: ' + str(my_st[1]))
    canvas.drawString(30,510,'Petrification or Polymorph: ' + str(my_st[2]))
    canvas.drawString(30,500,'Breath Weapon: ' + str(my_st[3]))
    canvas.drawString(30,490,'Spell: ' + str(my_st[4]))
    canvas.line(30,480,225,480)

    canvas.setFont('Helvetica', 12)
    canvas.drawString(30,465,'Combat')
    canvas.drawString(30,445,'Hit Points: ' + str(my_hp))
    canvas.drawString(30,390,'Base THAC0: ' + str(thac0))
    if my_class == 'Fighter':
        canvas.drawString(30,375,'Melee THAC0: ' + str(thac0 - 1) + ' (Specialist)')
    else:
        canvas.drawString(30,375,'Melee THAC0: ' + str(thac0))
    canvas.drawString(30,360,'Missile THAC0: ' + str(thac0 - dex_att[1]))
    canvas.line(30,355,225,355)
    canvas.drawString(30,340,'Armor')
    canvas.drawString(30,325,'Natural armor class: ' + str(10 + dex_att[2]))
    canvas.drawString(30,310,'Armor - ' + my_armor + ': AC ' + str(my_AC + dex_att[2]))
    canvas.line(225,560,225,295)

    canvas.drawString(230,545,'Weapon Proficiencies')
    canvas.setFont('Helvetica', 8)
    x = 530
    y = 0
    z = 530
    for i in range (0, len(my_wprofs)):
        if y == 23:
            canvas.drawString(340,z,my_wprofs[i])
            z -= 10
        else:
            canvas.drawString(230,x,my_wprofs[i])
            x -= 10
            y += 1
    
    canvas.setFont('Helvetica', 12)
    canvas.drawString(420,545,'Non-Weapon Proficiencies')
    canvas.setFont('Helvetica', 8)

    x = 530
    for i in range (0, len(my_nwprofs)):
        canvas.drawString(420,x,my_nwprofs[i][0])
        canvas.drawString(500,x,str(my_nwprofs[i][2]))
        canvas.drawString(520,x,str(my_nwprofs[i][3]))
        x -= 10

    canvas.setFont('Helvetica', 12)
    canvas.line(30,295,580,295)

    if my_race != 'Human':
        canvas.line(380,295,380,140)
        specialR = specialRace(my_race)
        canvas.drawString(390,280,str(my_race)+' Abilities')
        canvas.setFont('Helvetica', 8)
        y = 250
        for i in range(0,len(specialR)):
            canvas.drawString(390,y,specialR[i])
            y -= 15
    
    canvas.setFont('Helvetica', 12)

    if my_class == 'Fighter':
        canvas.drawString(30,280,'Fighter Class')
        my_xp, S_Att_R, Att_R, followers = classData(char, 'Fighter')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Specialist Attacks/Round:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(40,205,'Melee')
        canvas.drawString(70,205,'Light X-bow')
        canvas.drawString(120,205,'Heavy X-bow')
        canvas.drawString(180,205,'Thrown Dagger')
        canvas.drawString(240,205,'Thrown Dart')
        canvas.drawString(300,205,'Other Thrown')
        canvas.drawString(40,190,str(S_Att_R[0]))
        canvas.drawString(70,190,str(S_Att_R[1]))
        canvas.drawString(120,190,str(S_Att_R[2]))
        canvas.drawString(180,190,str(S_Att_R[3]))
        canvas.drawString(240,190,str(S_Att_R[4]))
        canvas.drawString(300,190,str(S_Att_R[5]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,170,'Non-Specialist Attacks/Round: ' + str(Att_R))
        canvas.drawString(30,140,'Followers:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(40,125,'Leader:')
        canvas.drawString(80,125,str(followers[0]))
        canvas.drawString(40,105,'Troops:')
        canvas.drawString(80,105,str(followers[1]))
        canvas.drawString(40,80,'Elite:')
        canvas.drawString(80,80,str(followers[2]))        
    elif my_class == 'Paladin':
        canvas.drawString(30,280,'Paladin Class')
        my_xp, Att_R, sLevel, spellsByLevel, my_Gspheres, my_Mspheres = classData(char, my_class)
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Attacks/Round: ' + str(Att_R))
        canvas.drawString(30,190,'Priest Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,190,'Casting Level')
        canvas.drawString(180,190,'1st')
        canvas.drawString(200,190,'2nd')
        canvas.drawString(220,190,'3rd')
        canvas.drawString(240,190,'4th')
        canvas.drawString(120,175,str(sLevel))
        canvas.drawString(180,175,str(spellsByLevel[0]))
        canvas.drawString(200,175,str(spellsByLevel[1]))
        canvas.drawString(220,175,str(spellsByLevel[2]))
        canvas.drawString(240,175,str(spellsByLevel[3]))
        canvas.setFont('Helvetica', 12)
    elif my_class == 'Ranger':
        my_xp, Att_R, thief_skills, casting_lvl, priest_spells, my_Gspheres, my_Mspheres, followers = classData(char, 'Ranger')
        canvas.drawString(30,280,'Ranger Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Attacks/Round: ' + str(Att_R))
        canvas.drawString(30,190,'Priest Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,190,'Casting Level')
        canvas.drawString(180,190,'1st')
        canvas.drawString(200,190,'2nd')
        canvas.drawString(220,190,'3rd')
        canvas.drawString(120,175,str(casting_lvl))
        canvas.drawString(180,175,str(priest_spells[0]))
        canvas.drawString(200,175,str(priest_spells[1]))
        canvas.drawString(220,175,str(priest_spells[2]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,155,'Priest Spheres:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,155,'Plant, Animal')
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,130,'Rogue Skills:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,130,'Hide in Shadows:')
        canvas.drawString(190,130,str(thief_skills[0]))
        canvas.drawString(120,115,'Move Silently:')
        canvas.drawString(190,115,str(thief_skills[1]))

        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,100,'Followers:')
        canvas.setFont('Helvetica', 8)
        y = 100
        z = 100
        for i in range (0, len(followers)):
            if y <= 40:
                canvas.drawString(220,z,followers[i])
                z -= 10 
            canvas.drawString(120,y,followers[i])
            y -= 10
    elif my_class == 'Mage':
        my_xp, wspellsByLevel, school = classData(char, 'Mage')
        canvas.drawString(30,280,'Mage Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Wizard Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(260,220,'8th')
        canvas.drawString(280,220,'9th')
        canvas.drawString(120,205,str(wspellsByLevel[0]))
        canvas.drawString(140,205,str(wspellsByLevel[1]))
        canvas.drawString(160,205,str(wspellsByLevel[2]))
        canvas.drawString(180,205,str(wspellsByLevel[3]))
        canvas.drawString(200,205,str(wspellsByLevel[4]))
        canvas.drawString(220,205,str(wspellsByLevel[5]))
        canvas.drawString(240,205,str(wspellsByLevel[6]))
        canvas.drawString(260,205,str(wspellsByLevel[7]))
        canvas.drawString(280,205,str(wspellsByLevel[8]))
    elif my_class == 'Wizard':
        my_xp, wspellsByLevel, school = classData(char, 'Wizard')
        canvas.drawString(30,280,'Wizard Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Wizard Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(260,220,'8th')
        canvas.drawString(280,220,'9th')
        canvas.drawString(120,205,str(wspellsByLevel[0]))
        canvas.drawString(140,205,str(wspellsByLevel[1]))
        canvas.drawString(160,205,str(wspellsByLevel[2]))
        canvas.drawString(180,205,str(wspellsByLevel[3]))
        canvas.drawString(200,205,str(wspellsByLevel[4]))
        canvas.drawString(220,205,str(wspellsByLevel[5]))
        canvas.drawString(240,205,str(wspellsByLevel[6]))
        canvas.drawString(260,205,str(wspellsByLevel[7]))
        canvas.drawString(280,205,str(wspellsByLevel[8]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Wizard School Specialization: ' + str(school[1]))
        canvas.drawString(30,160,'Opposition School(s): ' + str(school[2]))
    elif my_class == 'Illusionist':
        my_xp, wspellsByLevel, school = classData(char, 'Illusionist')
        canvas.drawString(30,280,'Wizard Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Wizard Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(260,220,'8th')
        canvas.drawString(280,220,'9th')
        canvas.drawString(120,205,str(wspellsByLevel[0]))
        canvas.drawString(140,205,str(wspellsByLevel[1]))
        canvas.drawString(160,205,str(wspellsByLevel[2]))
        canvas.drawString(180,205,str(wspellsByLevel[3]))
        canvas.drawString(200,205,str(wspellsByLevel[4]))
        canvas.drawString(220,205,str(wspellsByLevel[5]))
        canvas.drawString(240,205,str(wspellsByLevel[6]))
        canvas.drawString(260,205,str(wspellsByLevel[7]))
        canvas.drawString(280,205,str(wspellsByLevel[8]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Wizard School Specialization: ' + str(school[1]))
        canvas.drawString(30,160,'Opposition School(s): ' + str(school[2]))
    elif my_class == 'Cleric':
        my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Cleric')
        canvas.drawString(30,280,'Cleric Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Priest Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(120,205,str(pspellsByLevel[0]))
        canvas.drawString(140,205,str(pspellsByLevel[1]))
        canvas.drawString(160,205,str(pspellsByLevel[2]))
        canvas.drawString(180,205,str(pspellsByLevel[3]))
        canvas.drawString(200,205,str(pspellsByLevel[4]))
        canvas.drawString(220,205,str(pspellsByLevel[5]))
        canvas.drawString(240,205,str(pspellsByLevel[6]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Greater Spheres:')
        canvas.setFont('Helvetica', 8)
        x1 = 140
        items = 0
        x2 = 140
        x3 = 140
        x4 = 140
        for i in range (0, len(my_Gspheres)):
            if items >= 9:
                canvas.drawString(x4,135,my_Gspheres[i])
                x4 += 60
            elif items >= 6:
                canvas.drawString(x3,150,my_Gspheres[i])
                x3 += 60
                items += 1
            elif items >= 3:
                canvas.drawString(x2,165,my_Gspheres[i])
                x2 += 60
                items += 1
            else:
                canvas.drawString(x1,180,my_Gspheres[i])
                x1 += 60
                items += 1
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,120,'Minor Spheres:')
        canvas.setFont('Helvetica', 8)
        x = 140
        for i in range (0, len(my_Mspheres)):
            canvas.drawString(x,120,my_Mspheres[i])
            x += 60
    elif my_class == 'Druid':
        my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Druid')
        canvas.drawString(30,280,'Druid Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Priest Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(120,205,str(pspellsByLevel[0]))
        canvas.drawString(140,205,str(pspellsByLevel[1]))
        canvas.drawString(160,205,str(pspellsByLevel[2]))
        canvas.drawString(180,205,str(pspellsByLevel[3]))
        canvas.drawString(200,205,str(pspellsByLevel[4]))
        canvas.drawString(220,205,str(pspellsByLevel[5]))
        canvas.drawString(240,205,str(pspellsByLevel[6]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Greater Spheres:')
        canvas.setFont('Helvetica', 8)
        x1 = 140
        items = 0
        x2 = 140
        x3 = 140
        x4 = 140
        for i in range (0, len(my_Gspheres)):
            if items >= 9:
                canvas.drawString(x4,135,my_Gspheres[i])
                x4 += 60
            elif items >= 6:
                canvas.drawString(x3,150,my_Gspheres[i])
                x3 += 60
                items += 1
            elif items >= 3:
                canvas.drawString(x2,165,my_Gspheres[i])
                x2 += 60
                items += 1
            else:
                canvas.drawString(x1,180,my_Gspheres[i])
                x1 += 60
                items += 1
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,120,'Minor Spheres:')
        canvas.setFont('Helvetica', 8)
        x = 140
        for i in range (0, len(my_Mspheres)):
            canvas.drawString(x,120,my_Mspheres[i])
            x += 60
    elif my_class == 'Priest':
        my_xp, pspellsByLevel, my_deity, my_Gspheres, my_Mspheres, my_Gpower, my_weapons = classData(char, my_class)
        canvas.drawString(30,280,'Priest Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Priest Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,220,'1st')
        canvas.drawString(140,220,'2nd')
        canvas.drawString(160,220,'3rd')
        canvas.drawString(180,220,'4th')
        canvas.drawString(200,220,'5th')
        canvas.drawString(220,220,'6th')
        canvas.drawString(240,220,'7th')
        canvas.drawString(120,205,str(pspellsByLevel[0]))
        canvas.drawString(140,205,str(pspellsByLevel[1]))
        canvas.drawString(160,205,str(pspellsByLevel[2]))
        canvas.drawString(180,205,str(pspellsByLevel[3]))
        canvas.drawString(200,205,str(pspellsByLevel[4]))
        canvas.drawString(220,205,str(pspellsByLevel[5]))
        canvas.drawString(240,205,str(pspellsByLevel[6]))
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Greater Spheres:')
        canvas.setFont('Helvetica', 8)
        x1 = 140
        items = 0
        x2 = 140
        x3 = 140
        for i in range (0, len(my_Gspheres)):
            if items >= 6:
                canvas.drawString(x3,150,my_Gspheres[i])
                x3 += 60
            elif items >= 3:
                canvas.drawString(x2,165,my_Gspheres[i])
                x2 += 60
                items += 1
            else:
                canvas.drawString(x1,180,my_Gspheres[i])
                x1 += 60
                items += 1
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,120,'Minor Spheres:')
        canvas.setFont('Helvetica', 8)
        x1 = 140
        for i in range (0, len(my_Mspheres)):
            canvas.drawString(x1,120,my_Mspheres[i])
            x1 += 60

        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,90,'Deity: ' + str(my_deity))
        canvas.drawString(30,70,'Granted Power: ' + str(my_Gpower))
    elif my_class == 'Thief':
        my_xp, thief_skills, backstab, followers = classData(char, 'Thief')
        canvas.drawString(30,280,'Thief Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Thief Skills:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(50,205,'Pick Pockets:')
        canvas.drawString(160,205,'Open Locks:')
        canvas.drawString(50,190,'Find/Remove Traps:')
        canvas.drawString(160,190,'Move Silently:')
        canvas.drawString(50,175,'Hide in Shadows:')
        canvas.drawString(160,175,'Detect Noise:')
        canvas.drawString(50,160,'Climb Walls:')
        canvas.drawString(160,160,'Read Languages:')
        canvas.drawString(130,205,str(thief_skills[0]) + '%')
        canvas.drawString(230,205,str(thief_skills[1]) + '%')
        canvas.drawString(130,190,str(thief_skills[2]) + '%')
        canvas.drawString(230,190,str(thief_skills[3]) + '%')
        canvas.drawString(130,175,str(thief_skills[4]) + '%')
        canvas.drawString(230,175,str(thief_skills[5]) + '%')
        canvas.drawString(130,160,str(thief_skills[6]) + '%')
        canvas.drawString(230,160,str(thief_skills[7]) + '%')
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,135,'Backstab Multiplier: x' + str(backstab))
        canvas.drawString(30,110,'Followers: ' + str(followers))
    elif my_class == 'Bard':
        my_xp, thief_skills, wspellsByLevel = classData(char, my_class)
        school = ['Mage','General','None']
        canvas.drawString(30,280,'Bard Class')
        canvas.drawString(30,250,'Experience Points: ' + str(my_xp))
        canvas.drawString(30,220,'Thief Skills:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(100,220,'Pick Pockets:')
        canvas.drawString(190,220,'Detect Noise:')
        canvas.drawString(100,205,'Climb Walls:')
        canvas.drawString(190,205,'Read Languages:')
        canvas.drawString(160,220,str(thief_skills[0]) + '%')
        canvas.drawString(260,220,str(thief_skills[1]) + '%')
        canvas.drawString(160,205,str(thief_skills[2]) + '%')
        canvas.drawString(260,205,str(thief_skills[3]) + '%')
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,180,'Wizard Spells:')
        canvas.setFont('Helvetica', 8)
        canvas.drawString(120,180,'1st')
        canvas.drawString(140,180,'2nd')
        canvas.drawString(160,180,'3rd')
        canvas.drawString(180,180,'4th')
        canvas.drawString(200,180,'5th')
        canvas.drawString(220,180,'6th')
        canvas.drawString(120,165,str(wspellsByLevel[0]))
        canvas.drawString(140,165,str(wspellsByLevel[1]))
        canvas.drawString(160,165,str(wspellsByLevel[2]))
        canvas.drawString(180,165,str(wspellsByLevel[3]))
        canvas.drawString(200,165,str(wspellsByLevel[4]))
        canvas.drawString(220,165,str(wspellsByLevel[5]))
    else:
        # Multi-class Character
        canvas.showPage()
        canvas.setFont('Helvetica', 12)
        canvas.drawString(30,750,'Multi-class Characteristics')
        canvas.line(30,740,580,740)

        if 'Fighter' in my_class:
            canvas.drawString(30,720,'Fighter Class')
            my_xp, S_Att_R, Att_R, followers = classData(char, 'Fighter')
            canvas.drawString(30,690,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,660,'Specialist Attacks/Round:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(180,660,'Melee')
            canvas.drawString(215,660,'Light X-bow')
            canvas.drawString(285,660,'Heavy X-bow')
            canvas.drawString(355,660,'Thrown Dagger')
            canvas.drawString(425,660,'Thrown Dart')
            canvas.drawString(495,660,'Other Missiles(not bow)')
            canvas.drawString(180,645,str(S_Att_R[0]))
            canvas.drawString(215,645,str(S_Att_R[1]))
            canvas.drawString(285,645,str(S_Att_R[2]))
            canvas.drawString(355,645,str(S_Att_R[3]))
            canvas.drawString(425,645,str(S_Att_R[4]))
            canvas.drawString(495,645,str(S_Att_R[5]))
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,625,'Non-Specialist Attacks/Round: ' + str(Att_R))
            canvas.drawString(30,595,'Followers:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(40,580,'Leader:')
            canvas.drawString(130,580,str(followers[0]))
            canvas.drawString(40,560,'Troops (0th-level):')
            canvas.drawString(130,560,str(followers[1]))
            canvas.drawString(40,540,'Elite Units:')
            canvas.drawString(130,540,str(followers[2]))
            canvas.setFont('Helvetica', 12)
            canvas.line(30,530,580,530)
        
        if 'Mage' in my_class:
            my_xp, wspellsByLevel, school = classData(char, 'Wizard')
            canvas.drawString(30,500,'Wizard Class')
            canvas.drawString(30,470,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,440,'Wizard Spells:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(120,440,'1st')
            canvas.drawString(140,440,'2nd')
            canvas.drawString(160,440,'3rd')
            canvas.drawString(180,440,'4th')
            canvas.drawString(200,440,'5th')
            canvas.drawString(220,440,'6th')
            canvas.drawString(240,440,'7th')
            canvas.drawString(260,440,'8th')
            canvas.drawString(280,440,'9th')
            canvas.drawString(120,425,str(wspellsByLevel[0]))
            canvas.drawString(140,425,str(wspellsByLevel[1]))
            canvas.drawString(160,425,str(wspellsByLevel[2]))
            canvas.drawString(180,425,str(wspellsByLevel[3]))
            canvas.drawString(200,425,str(wspellsByLevel[4]))
            canvas.drawString(220,425,str(wspellsByLevel[5]))
            canvas.drawString(240,425,str(wspellsByLevel[6]))
            canvas.drawString(260,425,str(wspellsByLevel[7]))
            canvas.drawString(280,425,str(wspellsByLevel[8]))
            canvas.setFont('Helvetica', 12)
            canvas.line(30,370,580,370)
        
        if 'Illusionist' in my_class:
            my_xp, wspellsByLevel, school = classData(char, 'Wizard')
            canvas.drawString(30,500,'Wizard Class')
            canvas.drawString(30,470,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,440,'Wizard Spells:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(120,440,'1st')
            canvas.drawString(140,440,'2nd')
            canvas.drawString(160,440,'3rd')
            canvas.drawString(180,440,'4th')
            canvas.drawString(200,440,'5th')
            canvas.drawString(220,440,'6th')
            canvas.drawString(240,440,'7th')
            canvas.drawString(260,440,'8th')
            canvas.drawString(280,440,'9th')
            canvas.drawString(120,425,str(wspellsByLevel[0]))
            canvas.drawString(140,425,str(wspellsByLevel[1]))
            canvas.drawString(160,425,str(wspellsByLevel[2]))
            canvas.drawString(180,425,str(wspellsByLevel[3]))
            canvas.drawString(200,425,str(wspellsByLevel[4]))
            canvas.drawString(220,425,str(wspellsByLevel[5]))
            canvas.drawString(240,425,str(wspellsByLevel[6]))
            canvas.drawString(260,425,str(wspellsByLevel[7]))
            canvas.drawString(280,425,str(wspellsByLevel[8]))
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,400,'Wizard School Specialization: ' + str(school[1]))
            canvas.drawString(30,380,'Opposition School(s): ' + str(school[2]))
            canvas.line(30,370,580,370)

        if 'Cleric' in my_class:
            my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Cleric')
            canvas.drawString(30,340,'Cleric Class')
            canvas.drawString(30,310,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,280,'Priest Spells:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(120,280,'1st')
            canvas.drawString(140,280,'2nd')
            canvas.drawString(160,280,'3rd')
            canvas.drawString(180,280,'4th')
            canvas.drawString(200,280,'5th')
            canvas.drawString(220,280,'6th')
            canvas.drawString(240,280,'7th')
            canvas.drawString(120,265,str(pspellsByLevel[0]))
            canvas.drawString(140,265,str(pspellsByLevel[1]))
            canvas.drawString(160,265,str(pspellsByLevel[2]))
            canvas.drawString(180,265,str(pspellsByLevel[3]))
            canvas.drawString(200,265,str(pspellsByLevel[4]))
            canvas.drawString(220,265,str(pspellsByLevel[5]))
            canvas.drawString(240,265,str(pspellsByLevel[6]))
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,240,'Greater Spheres:')
            canvas.setFont('Helvetica', 8)
            x1 = 140
            items = 0
            x2 = 140
            x3 = 140
            x4 = 140
            for i in range (0, len(my_Gspheres)):
                if items >= 9:
                    canvas.drawString(x4,195,my_Gspheres[i])
                    x4 += 60
                elif items >= 6:
                    canvas.drawString(x3,210,my_Gspheres[i])
                    x3 += 60
                    items += 1
                elif items >= 3:
                    canvas.drawString(x2,225,my_Gspheres[i])
                    x2 += 60
                    items += 1
                else:
                    canvas.drawString(x1,240,my_Gspheres[i])
                    x1 += 60
                    items += 1
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,180,'Minor Spheres:')
            canvas.setFont('Helvetica', 8)
            x = 140
            for i in range (0, len(my_Mspheres)):
                canvas.drawString(x,180,my_Mspheres[i])
                x += 60
            canvas.setFont('Helvetica', 12)
            canvas.line(30,170,580,170)

        if 'Druid' in my_class:
            my_xp, pspellsByLevel, my_Gspheres, my_Mspheres = classData(char, 'Druid')
            canvas.drawString(30,340,'Druid Class')
            canvas.drawString(30,310,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,280,'Priest Spells:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(120,280,'1st')
            canvas.drawString(140,280,'2nd')
            canvas.drawString(160,280,'3rd')
            canvas.drawString(180,280,'4th')
            canvas.drawString(200,280,'5th')
            canvas.drawString(220,280,'6th')
            canvas.drawString(240,280,'7th')
            canvas.drawString(120,265,str(pspellsByLevel[0]))
            canvas.drawString(140,265,str(pspellsByLevel[1]))
            canvas.drawString(160,265,str(pspellsByLevel[2]))
            canvas.drawString(180,265,str(pspellsByLevel[3]))
            canvas.drawString(200,265,str(pspellsByLevel[4]))
            canvas.drawString(220,265,str(pspellsByLevel[5]))
            canvas.drawString(240,265,str(pspellsByLevel[6]))
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,240,'Greater Spheres:')
            canvas.setFont('Helvetica', 8)
            x1 = 140
            items = 0
            x2 = 140
            x3 = 140
            x4 = 140
            for i in range (0, len(my_Gspheres)):
                if items >= 9:
                    canvas.drawString(x4,195,my_Gspheres[i])
                    x4 += 60
                elif items >= 6:
                    canvas.drawString(x3,210,my_Gspheres[i])
                    x3 += 60
                    items += 1
                elif items >= 3:
                    canvas.drawString(x2,225,my_Gspheres[i])
                    x2 += 60
                    items += 1
                else:
                    canvas.drawString(x1,240,my_Gspheres[i])
                    x1 += 60
                    items += 1
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,180,'Minor Spheres:')
            canvas.setFont('Helvetica', 8)
            x = 140
            for i in range (0, len(my_Mspheres)):
                canvas.drawString(x,180,my_Mspheres[i])
                x += 60
            canvas.setFont('Helvetica', 12)
            canvas.line(30,170,580,170)

        if 'Thief' in my_class:
            my_xp, thief_skills, backstab, followers = classData(char, 'Thief')
            canvas.drawString(30,140,'Thief Class')
            canvas.drawString(30,120,'Experience Points: ' + str(my_xp))
            canvas.drawString(30,100,'Thief Skills:')
            canvas.setFont('Helvetica', 8)
            canvas.drawString(100,90,'Pick Pockets:')
            canvas.drawString(210,90,'Open Locks:')
            canvas.drawString(100,75,'Find/Remove Traps:')
            canvas.drawString(210,75,'Move Silently:')
            canvas.drawString(100,60,'Hide in Shadows:')
            canvas.drawString(210,60,'Detect Noise:')
            canvas.drawString(100,45,'Climb Walls:')
            canvas.drawString(210,45,'Read Languages:')
            canvas.drawString(180,90,str(thief_skills[0]) + '%')
            canvas.drawString(280,90,str(thief_skills[1]) + '%')
            canvas.drawString(180,75,str(thief_skills[2]) + '%')
            canvas.drawString(280,75,str(thief_skills[3]) + '%')
            canvas.drawString(180,60,str(thief_skills[4]) + '%')
            canvas.drawString(280,60,str(thief_skills[5]) + '%')
            canvas.drawString(180,45,str(thief_skills[6]) + '%')
            canvas.drawString(280,45,str(thief_skills[7]) + '%')
            canvas.setFont('Helvetica', 12)
            canvas.drawString(30,30,'Backstab Multiplier: x' + str(backstab))
            canvas.drawString(30,15,'Followers: ' + str(followers))

    if 'Mage' in my_class or 'Illusionist' in my_class or my_class == 'Wizard' or my_class == 'Bard':
        my_spells = getWizardSpells(my_class, school, wspellsByLevel)
        csvWizardSpells(my_spells,file_stem)
    
    if 'Cleric' in my_class or 'Druid' in my_class or my_class == 'Priest':
        my_spells = getPriestSpells(pspellsByLevel, my_Gspheres, my_Mspheres, my_class)
        csvPriestSpells(my_spells,file_stem)
    elif my_class == 'Ranger':
        my_spells = getPriestSpells(priest_spells, my_Gspheres, my_Mspheres, my_class)
        csvPriestSpells(my_spells,file_stem)
    elif my_class == 'Paladin':
        my_spells = getPriestSpells(spellsByLevel, my_Gspheres, my_Mspheres, my_class)
        csvPriestSpells(my_spells,file_stem)

    canvas.save()


#--------------------------------------
# Note the racial poison save bonus
#--------------------------------------
def poisonNote(char):
    if char['poison_save_bonus']:
        return ' (+' + str(char['poison_save_bonus']) + ' vs poison)'
    return ''

#--------------------------------------
# Print one character to the console
#--------------------------------------
def printConsole(char, code=None):
    my_class = char['class']
    scores = scoreList(char)
    my_st = savesList(char)

    # Print name of character
    print('------------------------')
    print(char['name'])

    # Print alignment, race, class. and level
    print('\nAlignment: ' + char['alignment'] + ' Gender: ' + char['gender'] + '  Race: ' + char['race'] + '  Class: ' + my_class + '  Level: ' + levelText(char))
    if char['limited_by_race']:
        print('Level limited by race: ' + ', '.join(char['limited_by_race']))

    # Print height, weight, and age
    print('Height: ' + str(char['height_inches']) + ' inches  Weight: ' + str(char['weight_pounds']) + ' lbs.  Age: ' + str(char['age']) + ' years')

    # Print HP and THAC0
    print('\nHP = ' + str(char['hit_points']) + '\tTHAC0 = ' + str(char['thac0']) + '\tAC = ' + str(char['armor_class']) + '\n')

    # Print ability scores
    print('_________')
    printScores(char)
    print('_________')

    # Print Saving Throws
    print('\nSaving Throws:')
    print('Paralyzation, Poison, or Death Magic: ' + str(my_st[0]) + poisonNote(char))
    print('Rod, Staff, or Wand: ' + str(my_st[1]))
    print('Petrification or Polymorph: ' + str(my_st[2]))
    print('Breath Weapon: ' + str(my_st[3]))
    print('Spell: ' + str(my_st[4]))

    # Print class-specific data
    printClassData(char)

    print('\nSeed: ' + str(char['seed']) + '  (roll this character again with -s ' + str(char['seed']) + ')')
    if code:
        print('Share code: ' + code + '  (the iPhone app or -k ' + code + ' rebuilds this character)')
    print('=======================================\n\n')

def usage():
    print('2E_character_generator.py -c <class> -r <race> -l <level> -n <number> -o <pdf, con or json> -s <seed> -k <share code>')

#######################################
#######################################
def main(argv):

    number = 1
    cRequest = None
    rRequest = None
    lRequest = 1
    output = 'pdf'
    seed = None
    code = None

    try:
        opts, args = getopt.getopt(argv,"hc:r:l:n:o:s:k:")
    except getopt.GetoptError:
        usage()
        sys.exit(2)
    for opt, arg in opts:
        if opt == '-h':
            usage()
            print('\n\t-o pdf: Print to PDF (default)    con: Print to console    json: Print JSON')
            print('\t-s seed: Roll the same characters again; with -n, the seeds count up from it')
            print('\t-k code: Rebuild the character a share code names (from the console output or the iPhone app)')
            print('\n\tClasses are ' + ', '.join(charClass))
            print('\n\tRaces are ' + ', '.join(charRace))
            print('\n\tAllowed classes for each race are listed in rules/races.json')
            print('\n\tSee AD&D 2e rules for race/class restrictions\n')
            print('\tDefault setting is to generate 1 random level 1 character\n')
            sys.exit()
        if opt == '-c':
            cRequest = arg
        if opt == '-r':
            rRequest = arg
        if opt == '-l':
            try:
                lRequest = int(arg)
            except ValueError:
                print(arg + ' is not a valid level option. Run 2E_character_generator.py -h for help.')
                sys.exit()
        if opt == '-n':
            number = int(arg)
        if opt == '-s':
            try:
                seed = int(arg)
            except ValueError:
                print(arg + ' is not a valid seed. Seeds are whole numbers.')
                sys.exit()
        if opt == '-k':
            code = arg
        if opt == '-o':
            output = arg
            if arg not in ('pdf', 'con', 'json'):
                print(arg + ' is not a valid output option. Run 2E_character_generator.py -h for help.')
                sys.exit()

    # Set character level to request if valid (1-20)
    if not 1 <= lRequest < 21:
        print('Character level can only be 1-20')
        sys.exit()

    names = rules_engine.load_names()

    # A share code holds the whole request: seed, level, race, class and locks
    locks = None
    if code is not None:
        try:
            request = share_codes.decode_share_code(code, names)
        except RulesError as error:
            print(str(error))
            sys.exit(2)
        if not request['rules_match']:
            print('Note: this share code was made with a different version of the rules, so the character may differ.')
        seed, lRequest, rRequest, cRequest = request['seed'], request['level'], request['race'], request['class_name']
        locks = request['locks'] or None
        number = 1

    if seed is None:
        seed = random.SystemRandom().randrange(2**32)
    characters = []

    # Generate requested number of characters
    # Default is 1
    for x in range(0, number):
        char_seed = seed + x
        try:
            char = rules_engine.generate_character(char_seed, lRequest, rRequest, cRequest, names, locks)
        except RulesError as error:
            print(str(error) + ' Run 2E_character_generator.py -h for help.')
            sys.exit()

        # Weapon, nonweapon proficiency, spell and follower picks still use
        #  Python's random module; seed it so they repeat too
        random.seed(char_seed)

        if output == 'json':
            characters.append(char)
        elif output == 'pdf':
            printSheet(char)
        else:
            printConsole(char, share_codes.encode_share_code(char_seed, lRequest, rRequest, cRequest, locks, names))

    if output == 'json':
        print(json.dumps(characters[0] if number == 1 else characters, indent=2))


#======================================

if __name__ == "__main__":
    main(sys.argv[1:])
