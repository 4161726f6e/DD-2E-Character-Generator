#######################################
# AD&D 2nd Edition                    #
# Random Character Generator:         #
#  Non-Weapon Proficiencies           #
#                                     #
# Adds NWPs to randomly               #
#  generated character                #
#######################################

import random, json, os

_NWP_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rules', 'nonweapon_proficiencies.json')
with open(_NWP_FILE, encoding='utf-8') as _f:
    _NWP = json.load(_f)

#--------------------------------------
# Fresh copy of one proficiency group
#  as [name, slots, ability, modifier]
#--------------------------------------
def _nwp_list(group):
    return [[p['name'], p['slots'], p['ability'], p['modifier']] for p in _NWP[group]]

#--------------------------------------
# Search a 2D list for a value
#--------------------------------------
def in_List(my_list, value):
    for row in my_list:
        if value in row:
            return True
    return False

#--------------------------------------
# Randomly select nonweapon profs
#--------------------------------------
def selectNWP(my_class, nwprofs):
    my_nwprofs = []
    general_nwp = _nwp_list('general')
    priest_nwp = _nwp_list('priest')
    rogue_nwp = _nwp_list('rogue')
    warrior_nwp = _nwp_list('warrior')
    wizard_nwp = _nwp_list('wizard')

    if my_class == 'Thief':
        # Pick from Rogue and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,2)
            if group == 1:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Bard':
        # Pick from Rogue, Warrior, Wizard, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,4)
            if group == 1:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            if group == 2:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            if group == 3:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    elif nwprofs > 1:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Wizard' or my_class == 'Mage' or my_class == 'Illusionist':
        # Pick from Wizard and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,2)
            if group == 1:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Druid':
        # Pick from Priest, Warrior, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Cleric' or my_class == 'Priest':
        # Pick from Priest and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,2)
            if group == 1:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Ranger':
        # Pick from Warrior, Wizard, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Paladin':
        # Pick from Warrior, Priest, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Fighter':
        # Pick from Warrior and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,2)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Fighter/Thief':
        # Pick from Warrior, Rogue, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Fighter/Cleric' or my_class == 'Fighter/Druid':
        # Pick from Warrior, Priest, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Fighter/Mage' or my_class == 'Fighter/Illusionist':
        # Pick from Warrior, Wizard, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Mage/Thief' or my_class == 'Illusionist/Thief':
        # Pick from Rogue, Wizard, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Cleric/Mage' or my_class == 'Cleric/Illusionist' or my_class == 'Cleric/Ranger':
        # Pick from Priest, Wizard, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Cleric/Thief':
        # Pick from Priest, Rogue, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,3)
            if group == 1:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            elif group == 2:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Druid/Mage' or my_class == 'Fighter/Mage/Cleric' or my_class == 'Fighter/Mage/Druid':
        # Pick from Priest, Wizard, Warrior, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,4)
            if group == 1:   # Priest NWP
                if len(priest_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(priest_nwp, 1):
                            prof_pick = random.randint(0,len(priest_nwp)-1)
                            my_nwprofs.append(priest_nwp[prof_pick])
                            nwprofs -= priest_nwp[prof_pick][1]
                            priest_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(priest_nwp)-1)
                        while nwprofs - priest_nwp[prof_pick][1] < 0:
                            if len(priest_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(priest_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(priest_nwp[prof_pick])
                        nwprofs -= priest_nwp[prof_pick][1]
                        priest_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            elif group == 3:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)
    elif my_class == 'Fighter/Mage/Thief':
        # Pick from Rogue, Wizard, Warrior, and General NWPs
        #  until all currently available NWP slots are full
        while nwprofs > 0:
            group = random.randint(1,4)
            if group == 1:   # Rogue NWP
                if len(rogue_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(rogue_nwp, 1):
                            prof_pick = random.randint(0,len(rogue_nwp)-1)
                            my_nwprofs.append(rogue_nwp[prof_pick])
                            nwprofs -= rogue_nwp[prof_pick][1]
                            rogue_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(rogue_nwp)-1)
                        while nwprofs - rogue_nwp[prof_pick][1] < 0:
                            if len(rogue_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(rogue_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(rogue_nwp[prof_pick])
                        nwprofs -= rogue_nwp[prof_pick][1]
                        rogue_nwp.pop(prof_pick)
            elif group == 2:   # Wizard NWP
                if len(wizard_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(wizard_nwp, 1):
                            prof_pick = random.randint(0,len(wizard_nwp)-1)
                            my_nwprofs.append(wizard_nwp[prof_pick])
                            nwprofs -= wizard_nwp[prof_pick][1]
                            wizard_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(wizard_nwp)-1)
                        while nwprofs - wizard_nwp[prof_pick][1] < 0:
                            if len(wizard_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(wizard_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(wizard_nwp[prof_pick])
                        nwprofs -= wizard_nwp[prof_pick][1]
                        wizard_nwp.pop(prof_pick)
            elif group == 3:   # Warrior NWP
                if len(warrior_nwp) > 0:    # NWP list is not empty
                    if nwprofs == 1:        # Only 1 NWP slot left
                        if in_List(warrior_nwp, 1):
                            prof_pick = random.randint(0,len(warrior_nwp)-1)
                            my_nwprofs.append(warrior_nwp[prof_pick])
                            nwprofs -= warrior_nwp[prof_pick][1]
                            warrior_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(warrior_nwp)-1)
                        while nwprofs - warrior_nwp[prof_pick][1] < 0:
                            if len(warrior_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(warrior_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(warrior_nwp[prof_pick])
                        nwprofs -= warrior_nwp[prof_pick][1]
                        warrior_nwp.pop(prof_pick)
            else:   # General NWP
                if len(general_nwp) > 0:
                    if nwprofs == 1:
                        if in_List(general_nwp, 1):
                            prof_pick = random.randint(0,len(general_nwp)-1)
                            my_nwprofs.append(general_nwp[prof_pick])
                            nwprofs -= general_nwp[prof_pick][1]
                            general_nwp.pop(prof_pick)
                    else:
                        prof_pick = random.randint(0,len(general_nwp)-1)
                        while nwprofs - general_nwp[prof_pick][1] < 0:
                            if len(general_nwp)-1 > 1:
                                prof_pick = random.randint(0,len(general_nwp)-1)
                            else:
                                prof_pick = 0
                        my_nwprofs.append(general_nwp[prof_pick])
                        nwprofs -= general_nwp[prof_pick][1]
                        general_nwp.pop(prof_pick)

    return my_nwprofs