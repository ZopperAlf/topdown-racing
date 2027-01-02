"""Builds the vehicles of the Wüstentour: buggy, two motorbikes with riders, raid car and truck, and their wheels.
Usage from the project folder: blender --background --factory-startup --python tools/make_desert.py [-- big_bike ...]
Coordinates are those of the game: x right, y up, z back.
"""
import bpy, math, os, sys

sys.dont_write_bytecode = True
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import blender_kit
from blender_kit import reset, done, tube, ball, box, limb, export, prism, ring

blender_kit.MATS = {
    "Body": ("E3A72B", .1, .4), "Accent": ("F4F1E8", 0, .45), "Dark": ("1B1D21", .1, .75), "Metal": ("9AA3AD", .7, .35),
    "Glass": ("10202C", .5, .12), "Suit": ("3A3F48", 0, .9), "Skin": ("D9A07A", 0, .8), "Lamp": ("FFF4D4", 0, .2), "Taillight": ("C0261A", 0, .4),
}
SIDES = (-1, 1)


def crew(x, y, z, lean=.06):
    """Driver in a seat, only what can be seen from above and behind."""
    box("Seat", (x, y + .16, z + .17), (.40, .62, .12), "Dark", -10, .04)
    box("SeatBase", (x, y - .10, z - .05), (.40, .12, .46), "Dark", bevel=.04)
    tube("Torso", (x, y - .02, z + .04), (x, y + .36, z + lean * .3), .15, "Suit", .18, 12)
    ball("Head", (x, y + .54, z), (.145, .165, .17), "Accent")
    box("Visor", (x, y + .54, z - .135), (.20, .09, .10), "Glass", bevel=.03)
    for s in SIDES:
        limb("Arm", [(x + s * .17, y + .32, z), (x + s * .20, y + .14, z - .20), (x + s * .11, y + .20, z - .42)], [.06, .05, .045], "Suit")


def buggy():
    reset()
    box("Floor", (0, .47, .05), (1.06, .10, 2.7), "Dark")
    prism("Nose", [(-1.98, .52), (-1.94, .64), (-1.0, .92), (-.80, .94), (-.80, .46), (-1.78, .44)], .46, "Body", .36, .05)
    box("Nose_Stripe", (0, .80, -1.42), (.20, .03, 1.02), "Accent", -16, .01)
    box("Dash", (0, .90, -.72), (.92, .12, .16), "Dark", bevel=.03)
    for s in SIDES:
        prism("Pod", [(-.86, .46), (-.70, .84), (.62, .90), (.86, .62), (.80, .46)], .14, "Body", .10, .03, s * .60)
        box("Pod_Num", (s * .745, .67, -.05), (.02, .25, .46), "Accent", bevel=.008)
        tube("Arm_F1", (s * .34, .50, -1.50), (s * .88, .42, -1.35), .030, "Metal", n=8)
        tube("Arm_F2", (s * .34, .50, -1.16), (s * .88, .42, -1.35), .030, "Metal", n=8)
        tube("Shock_F", (s * .36, .86, -1.24), (s * .76, .46, -1.34), .045, "Accent", n=8)
        tube("Arm_R1", (s * .44, .50, .80), (s * .88, .42, 1.25), .038, "Metal", n=8)
        tube("Arm_R2", (s * .30, .50, 1.35), (s * .88, .42, 1.25), .034, "Metal", n=8)
        tube("Shock_R", (s * .46, 1.06, 1.02), (s * .78, .46, 1.24), .05, "Accent", n=8)
        box("Mud_F", (s * .95, .90, -1.34), (.30, .035, .60), "Body", -6, .012)
        # cage
        for a, b in [((.44, .92, -.78), (.44, 1.52, -.18)), ((.44, 1.52, -.18), (.44, 1.54, .58)), ((.44, 1.54, .58), (.46, .92, 1.10)), ((.46, .92, 1.10), (.36, .78, 1.84)), ((.44, 1.54, .58), (.48, .50, .56)), ((.44, 1.20, -.50), (.58, .84, .0))]:
            tube("Cage", (s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), .034, "Dark", n=8)
            ball("CageJ", (s * b[0], b[1], b[2]), (.036, .036, .036), "Dark")
        crew(s * .235, .78, .18)
        ball("Lamp", (s * .24, .70, -1.86), (.085, .085, .05), "Lamp")
        for k in (.12, .33):
            ball("RoofLamp", (s * k, 1.62, -.22), (.085, .085, .055), "Lamp")
        box("Tail", (s * .33, .98, 1.86), (.15, .09, .04), "Taillight", bevel=.012)
        tube("Pipe", (s * .15, .84, 1.50), (s * .19, 1.10, 1.96), .045, "Metal", .058, 10)
    for y, z in ((1.52, -.18), (1.54, .58), (.95, 1.10), (.78, 1.84)):
        tube("Cross", (-.44, y, z), (.44, y, z), .034, "Dark", n=8)
    box("Roof", (0, 1.575, .20), (.84, .035, .80), "Body", bevel=.014)
    box("Roof_Stripe", (0, 1.598, .20), (.20, .012, .80), "Accent", bevel=.004)
    box("Engine", (0, .76, 1.34), (.56, .42, .62), "Metal", bevel=.05)
    box("Fan", (0, 1.00, 1.22), (.44, .16, .34), "Dark", bevel=.05)
    ring("Spare", (0, 1.12, 1.22), .24, .095, "Dark", "y")
    tube("Spare_Hub", (0, 1.07, 1.22), (0, 1.17, 1.22), .15, "Metal", n=14)
    tube("Bumper", (-.34, .58, -2.06), (.34, .58, -2.06), .036, "Dark", n=8)
    tube("Whip", (-.46, .92, 1.14), (-.52, 2.42, 1.44), .012, "Dark", n=6)
    prism("Flag", [(1.44, 2.14), (1.45, 2.42), (1.88, 2.30)], .008, "Taillight", bevel=0, x=-.52)
    export("assets/models/car_sandfloh.glb")


def bike(size=1.32):
    reset()
    for s in SIDES:
        tube("Fork", (s * .085, .30, -.77), (s * .085, 1.04, -.50), .030, "Metal")
        tube("ForkGuard", (s * .088, .34, -.765), (s * .088, .62, -.66), .038, "Body")
        tube("Swing", (s * .085, .31, .70), (s * .075, .44, .14), .030, "Metal")
        tube("Frame", (s * .10, .86, -.38), (s * .12, .48, -.20), .024, "Dark")
        tube("Frame2", (s * .10, .82, .10), (s * .11, .40, .14), .024, "Dark")
        prism("TankSide", [(-.46, .70), (-.40, .98), (-.02, .96), (.10, .74), (-.18, .58)], .05, "Body", .035, .02, s * .125)
        box("Plate", (s * .125, .80, .42), (.02, .20, .26), "Accent", 6, .01)
        tube("Peg", (s * .10, .38, .06), (s * .24, .38, .06), .018, "Metal", n=8)
        tube("Grip", (s * .24, 1.13, -.44), (s * .41, 1.11, -.40), .026, "Dark")
        box("Guard", (s * .36, 1.13, -.50), (.15, .09, .03), "Body", bevel=.012)
    box("Motor", (0, .48, -.03), (.25, .30, .34), "Metal", bevel=.04)
    tube("Cylinder", (0, .55, -.10), (0, .78, -.16), .085, "Dark")
    box("Skid", (0, .31, -.06), (.24, .05, .46), "Dark", bevel=.02)
    prism("Tank", [(-.44, .80), (-.36, 1.02), (-.06, .98), (.04, .84)], .12, "Body", .08, .03)
    box("SeatB", (0, .945, .24), (.20, .08, .62), "Dark", 5, .03)
    prism("TailB", [(.40, .86), (.40, .96), (.92, 1.04), (.92, 1.00)], .085, "Body", .07, .015)
    prism("Tower", [(-.66, .84), (-.74, .94), (-.68, 1.16), (-.54, 1.20), (-.52, .84)], .135, "Body", .105, .025)
    prism("Shield", [(-.70, 1.14), (-.585, 1.42), (-.56, 1.42), (-.56, 1.14)], .10, "Glass", .075, .01)
    ball("Lamp_F", (0, .99, -.725), (.085, .075, .035), "Lamp")
    box("Mud_F", (0, .70, -.80), (.13, .025, .50), "Body", -14, .01)
    tube("Bar", (-.26, 1.13, -.44), (.26, 1.13, -.44), .020, "Metal")
    tube("Pipe1", (.10, .62, -.22), (.15, .50, .10), .028, "Metal")
    tube("Pipe2", (.15, .50, .10), (.15, .78, .40), .030, "Metal")
    tube("Muffler", (.15, .78, .40), (.15, .90, .84), .055, "Metal")
    box("Lamp_R", (0, 1.00, .935), (.10, .05, .025), "Taillight", bevel=.008)
    # rider, standing on the pegs
    for s in SIDES:
        box("Boot", (s * .175, .45, .02), (.11, .12, .30), "Dark", bevel=.03)
        limb("Leg", [(s * .10, 1.13, .26), (s * .185, .84, -.06), (s * .175, .50, .07)], [.105, .085, .068], "Accent")
        ball("Knee", (s * .187, .85, -.085), (.075, .095, .06), "Dark")
        limb("ArmB", [(s * .22, 1.60, -.02), (s * .40, 1.38, -.12), (s * .33, 1.16, -.40)], [.080, .066, .052], "Body")
        ball("Glove", (s * .33, 1.15, -.43), (.055, .05, .06), "Dark")
    ball("Hip", (0, 1.14, .26), (.18, .14, .16), "Accent")
    tube("TorsoB", (0, 1.14, .25), (0, 1.58, .00), .165, "Body", .205, 16)
    ball("Shoulders", (0, 1.60, -.02), (.25, .12, .15), "Body")
    box("Pack", (0, 1.46, .24), (.28, .36, .16), "Dark", -30, .05)
    box("PackStripe", (0, 1.475, .332), (.20, .10, .02), "Accent", -30, .008)
    tube("Throat", (0, 1.64, -.04), (0, 1.76, -.10), .065, "Dark")
    ball("Helmet", (0, 1.86, -.13), (.155, .165, .19), "Accent")
    box("HelmetStripe", (0, 1.955, -.08), (.07, .16, .30), "Body", 12, .03)
    box("Chin", (0, 1.77, -.28), (.15, .09, .14), "Accent", bevel=.04)
    box("Goggles", (0, 1.865, -.285), (.20, .085, .07), "Glass", bevel=.025)
    box("Peak", (0, 1.98, -.32), (.19, .02, .20), "Body", 12, .008)
    export("assets/models/car_kolibri.glb", size)


def big_bike(size=1.42):
    """Heavy tourer with a boxer engine and cases; its rider sits."""
    reset()
    for s in SIDES:
        tube("Fork", (s * .105, .31, -.80), (s * .105, 1.06, -.50), .042, "Metal")
        tube("ForkTop", (s * .105, .70, -.645), (s * .105, 1.06, -.50), .052, "Dark")
        tube("Frame", (s * .12, .88, -.36), (s * .15, .44, -.24), .030, "Metal")
        tube("Frame2", (s * .13, .84, .16), (s * .14, .40, .16), .030, "Metal")
        # boxer: one cylinder on each side, with a bar around it
        tube("Cylinder", (s * .12, .50, -.17), (s * .30, .53, -.17), .095, "Dark", n=14)
        box("Head", (s * .345, .535, -.17), (.11, .17, .21), "Metal", bevel=.035)
        box("HeadLine", (s * .403, .535, -.17), (.012, .05, .15), "Dark", bevel=.004)
        limb("Bar", [(s * .14, .78, -.42), (s * .42, .66, -.34), (s * .42, .40, -.28), (s * .14, .32, -.26)], [.024, .024, .024, .024], "Dark")
        tube("Header", (s * .33, .46, -.20), (s * .15, .30, -.02), .032, "Metal")
        prism("TankSide", [(-.56, .74), (-.52, 1.00), (-.30, 1.10), (.02, 1.00), (.12, .80), (-.14, .64)], .075, "Body", .045, .03, s * .165)
        box("TankLine", (s * .243, .87, -.22), (.012, .07, .44), "Accent", 6, .005)
        prism("SidePanel", [(.06, .62), (.08, .82), (.52, .90), (.44, .70)], .035, "Dark", .03, .012, s * .15)
        box("Case", (s * .315, .74, .68), (.21, .38, .50), "Metal", bevel=.03)
        box("CaseLid", (s * .315, .935, .68), (.225, .05, .52), "Dark", bevel=.015)
        for z in (.52, .84):
            box("Strap", (s * .424, .74, z), (.012, .36, .045), "Dark", bevel=.003)
        box("CaseSign", (s * .424, .78, .68), (.012, .16, .20), "Accent", bevel=.004)
        tube("Peg", (s * .12, .38, .10), (s * .28, .38, .10), .020, "Metal", n=8)
        tube("Grip", (s * .28, 1.17, -.38), (s * .47, 1.15, -.32), .030, "Dark")
        box("Guard", (s * .41, 1.17, -.435), (.19, .12, .035), "Body", bevel=.014)
        ball("Lamp_F", (s * .075, 1.00, -.80), (.070, .070, .035), "Lamp")
        ball("Fog", (s * .25, .72, -.49), (.055, .055, .045), "Lamp")
        tube("MirrorArm", (s * .30, 1.18, -.38), (s * .36, 1.34, -.36), .012, "Dark", n=6)
        box("Mirror", (s * .37, 1.36, -.36), (.13, .08, .03), "Dark", bevel=.014)
    tube("Swing", (.13, .31, .78), (.11, .42, .18), .050, "Metal")  # one arm, with the shaft in it
    ball("Drive", (.11, .31, .78), (.07, .10, .10), "Metal")
    box("Motor", (0, .47, -.06), (.30, .36, .50), "Metal", bevel=.06)
    box("Skid", (0, .28, -.08), (.32, .05, .62), "Metal", bevel=.02)
    prism("Tank", [(-.52, .80), (-.46, 1.08), (-.28, 1.15), (-.04, 1.04), (.06, .86)], .17, "Body", .11, .04)
    tube("Cap", (0, 1.13, -.26), (0, 1.155, -.255), .045, "Metal")
    box("SeatB", (0, .94, .24), (.30, .11, .46), "Dark", 5, .045)
    box("SeatP", (0, 1.00, .60), (.27, .10, .34), "Dark", 3, .04)
    prism("Nose", [(-.86, .88), (-.84, 1.06), (-.70, 1.20), (-.50, 1.14), (-.50, .84)], .19, "Body", .14, .035)
    prism("Beak", [(-1.10, .83), (-1.08, .87), (-.72, .98), (-.72, .88)], .075, "Accent", .06, .015)
    prism("Shield", [(-.80, 1.15), (-.60, 1.58), (-.57, 1.58), (-.66, 1.13)], .17, "Glass", .13, .012)
    box("Mud_F", (0, .70, -.83), (.19, .03, .46), "Dark", -12, .012)
    box("Mud_R", (0, .76, 1.00), (.20, .03, .36), "Dark", 24, .012)
    tube("BarH", (-.30, 1.17, -.38), (.30, 1.17, -.38), .024, "Metal")
    tube("Muffler", (-.17, .46, .40), (-.20, .58, 1.02), .070, "Metal")
    tube("MufflerEnd", (-.20, .58, 1.02), (-.202, .588, 1.06), .050, "Dark")
    box("Rack", (0, 1.00, .92), (.30, .03, .32), "Metal", bevel=.01)
    tube("Roll", (-.30, 1.11, .90), (.30, 1.11, .90), .105, "Body", n=14)
    for s in SIDES:
        tube("RollStrap", (s * .17, 1.11, .90), (s * .21, 1.11, .90), .110, "Dark", n=14)
    box("Lamp_R", (0, .93, 1.10), (.17, .06, .03), "Taillight", bevel=.01)
    # rider, sitting upright
    for s in SIDES:
        box("Boot", (s * .215, .45, .06), (.12, .14, .32), "Dark", bevel=.035)
        limb("Leg", [(s * .11, 1.05, .24), (s * .265, .90, -.13), (s * .215, .50, .12)], [.120, .098, .078], "Suit")
        ball("Knee", (s * .270, .905, -.155), (.085, .10, .07), "Dark")
        limb("ArmB", [(s * .24, 1.56, .10), (s * .43, 1.33, -.02), (s * .385, 1.19, -.30)], [.092, .078, .060], "Suit")
        ball("Elbow", (s * .435, 1.33, .00), (.085, .085, .085), "Accent")
        ball("Glove", (s * .380, 1.185, -.335), (.062, .055, .07), "Dark")
    ball("Hip", (0, 1.07, .27), (.21, .15, .19), "Suit")
    tube("TorsoB", (0, 1.08, .27), (0, 1.54, .11), .190, "Suit", .235, 16)
    ball("Shoulders", (0, 1.56, .10), (.285, .135, .17), "Suit")
    tube("Band", (0, 1.34, .180), (0, 1.42, .152), .222, "Accent", .230, 16)  # reflecting
    tube("Throat", (0, 1.60, .08), (0, 1.72, .04), .075, "Dark")
    ball("Helmet", (0, 1.82, .02), (.165, .175, .20), "Body")
    box("HelmetStripe", (0, 1.925, .06), (.08, .15, .30), "Accent", 10, .03)
    box("Chin", (0, 1.735, -.10), (.23, .10, .18), "Dark", bevel=.045)
    box("Goggles", (0, 1.83, -.145), (.22, .11, .08), "Glass", bevel=.03)
    box("Peak", (0, 1.95, -.17), (.20, .02, .18), "Dark", 10, .008)
    export("assets/models/car_bison.glb", size)


def raid():
    reset()
    low = [(-2.02, .62), (-2.05, .88), (-1.96, 1.04), (-.82, 1.14), (1.96, 1.14), (2.04, 1.02), (2.02, .62), (1.80, .54), (-1.80, .54)]
    prism("Shell", low, .88, "Body", .83, .05)
    prism("Cabin", [(-.80, 1.10), (-.30, 1.62), (1.78, 1.66), (1.98, 1.10)], .815, "Glass", .67, .03)
    prism("RearSide", [(.82, 1.08), (.86, 1.66), (1.80, 1.685), (2.0, 1.08)], .83, "Body", .685, .03)
    box("RearGlass", (0, 1.40, 1.915), (1.02, .34, .03), "Glass", 18, .01)
    box("Roof", (0, 1.675, .76), (1.38, .06, 2.16), "Body", -1, .03)
    box("Hood_Vent", (0, 1.115, -1.30), (.62, .05, .50), "Dark", -5, .02)
    for s in SIDES:
        tube("PillarA", (s * .80, 1.13, -.80), (s * .665, 1.64, -.30), .038, "Body", n=8)
        box("PillarB", (s * .745, 1.38, .34), (.05, .56, .10), "Body", bevel=.01)
        for z in (-1.34, 1.30):  # wheel wells and flares
            tube("Well", (s * .70, .50, z), (s * .895, .50, z), .50, "Dark", n=24)
            for k in range(7):
                t = math.radians(-78 + 26 * k)
                box("Flare", (s * .915, .50 + math.cos(t) * .535, z + math.sin(t) * .535), (.15, .045, .255), "Accent", math.degrees(t), .012)
        box("Door_Line", (s * .872, .90, -.18), (.012, .40, .02), "Dark", bevel=0)
        box("Door_Line2", (s * .872, .90, .74), (.012, .40, .02), "Dark", bevel=0)
        box("Stripe", (s * .868, .985, -.02), (.02, .11, 1.52), "Accent", bevel=.006)
        box("Number", (s * .872, .80, .26), (.02, .22, .50), "Accent", bevel=.006)
        box("Sill", (s * .84, .50, -.02), (.12, .10, 1.62), "Dark", bevel=.02)
        box("Lamp", (s * .60, .88, -2.035), (.24, .17, .05), "Lamp", bevel=.03)
        box("Tail", (s * .68, .98, 2.035), (.16, .20, .04), "Taillight", bevel=.02)
        box("Flap_R", (s * .84, .36, 1.84), (.26, .30, .03), "Dark", -8, .01)
        box("Mirror", (s * .96, 1.22, -.52), (.14, .11, .09), "Dark", bevel=.03)
        for k in (.18, .50):
            ball("RoofLamp", (s * k, 1.80, -.20), (.115, .105, .07), "Lamp")
        tube("RackSide", (s * .60, 1.78, .28), (s * .60, 1.78, 1.72), .024, "Dark", n=8)
        for z in (.28, 1.0, 1.72):
            tube("RackLeg", (s * .60, 1.69, z), (s * .60, 1.78, z), .020, "Dark", n=6)
    box("LampBar", (0, 1.73, -.16), (1.24, .05, .10), "Dark", bevel=.02)
    tube("RackF", (-.60, 1.78, .28), (.60, 1.78, .28), .024, "Dark", n=8)
    tube("RackR", (-.60, 1.78, 1.72), (.60, 1.78, 1.72), .024, "Dark", n=8)
    for z in (.68, 1.36):
        ring("Spare", (0, 1.80, z), .25, .10, "Dark", "y")
        tube("SpareHub", (0, 1.74, z), (0, 1.86, z), .16, "Metal", n=14)
    box("Grille", (0, .88, -2.05), (.80, .20, .04), "Dark", bevel=.02)
    box("Bumper_F", (0, .62, -2.10), (1.56, .18, .20), "Dark", bevel=.05)
    tube("Bull", (-.44, .98, -2.16), (.44, .98, -2.16), .030, "Metal", n=8)
    for s in SIDES:
        tube("BullLeg", (s * .44, .60, -2.16), (s * .44, .98, -2.16), .030, "Metal", n=8)
    box("Bumper_R", (0, .62, 2.08), (1.50, .16, .16), "Dark", bevel=.05)
    limb("Snorkel", [(.90, 1.10, -.90), (.84, 1.40, -.52), (.76, 1.78, -.26)], [.045, .045, .05], "Dark")
    box("Ladder", (0, .92, 2.06), (.92, .22, .03), "Accent", bevel=.01)
    export("assets/models/car_karawan.glb")


def truck():
    reset()
    box("Chassis", (0, .82, .10), (.94, .20, 4.9), "Dark")
    cab = [(-2.52, .92), (-2.58, 1.50), (-2.40, 2.38), (-2.28, 2.46), (-1.06, 2.46), (-.98, 2.36), (-.98, .92)]
    prism("Cab", cab, 1.08, "Body", .99, .06)
    prism("Screen", [(-2.60, 1.60), (-2.435, 2.34), (-2.30, 2.34), (-2.46, 1.60)], .92, "Glass", .86, .03)
    box("Visor", (0, 2.40, -2.50), (1.84, .05, .34), "Dark", 14, .02)
    box("Grille", (0, 1.27, -2.57), (1.30, .44, .06), "Dark", -4, .03)
    box("Badge", (0, 1.27, -2.61), (.62, .16, .03), "Accent", -4, .01)
    box("Bumper_F", (0, .80, -2.56), (2.14, .34, .32), "Dark", bevel=.08)
    box("Cargo", (0, 1.78, .90), (2.16, 1.56, 3.20), "Accent", bevel=.05)
    for s in SIDES:
        box("SideGlass", (s * 1.03, 1.95, -1.78), (.05, .54, .78), "Glass", bevel=.02)
        box("DoorLine", (s * 1.075, 1.40, -1.30), (.02, .80, .02), "Dark", bevel=0)
        box("Stripe", (s * 1.085, 1.78, .90), (.02, .50, 3.00), "Body", bevel=.006)
        box("StripeLow", (s * 1.085, 1.16, .90), (.02, .14, 3.00), "Dark", bevel=.006)
        box("Number", (s * 1.10, 1.78, 1.52), (.02, .62, .92), "Accent", bevel=.006)
        box("Lamp", (s * .78, .86, -2.735), (.30, .15, .05), "Lamp", bevel=.03)
        box("LampLow", (s * .40, .86, -2.735), (.22, .12, .05), "Lamp", bevel=.03)
        box("Mirror", (s * 1.24, 2.02, -2.42), (.10, .38, .16), "Dark", bevel=.03)
        tube("MirrorArm", (s * 1.02, 2.10, -2.34), (s * 1.22, 2.10, -2.40), .020, "Dark", n=6)
        for z in (-1.60, 1.56):  # mudguards
            for k in range(6):
                t = math.radians(-70 + 28 * k)
                box("Guard", (s * .99, .56 + math.cos(t) * .70, z + math.sin(t) * .70), (.42, .05, .36), "Dark", math.degrees(t), .014)
        tube("Tank", (s * .84, .74, -.42), (s * .84, .74, .44), .25, "Metal", n=18)
        box("Tail", (s * .90, .88, 2.545), (.24, .15, .04), "Taillight", bevel=.02)
        box("Flap", (s * .96, .50, 2.38), (.40, .46, .03), "Dark", -5, .01)
        box("Ladder", (s * .55, 1.60, 2.515), (.30, .96, .03), "Body", bevel=.01)
        for k in (.22, .62):
            ball("RoofLamp", (s * k, 2.60, -2.18), (.13, .12, .08), "Lamp")
        tube("Stack", (s * .92, 1.0, -.84), (s * .92, 2.62, -.84), .060, "Metal", n=12)
    box("LampBar", (0, 2.52, -2.12), (1.56, .05, .12), "Dark", bevel=.02)
    box("Hatch", (0, 2.52, -1.50), (.62, .10, .56), "Dark", bevel=.03)
    box("Rear_Cross", (0, .82, 2.50), (2.06, .16, .10), "Dark", bevel=.03)
    box("RoofStripe", (0, 2.565, .90), (.60, .02, 3.00), "Body", bevel=.006)
    ring("Spare", (0, 1.60, 2.56), .30, .11, "Dark", "z")
    tube("SpareHub", (0, 1.60, 2.50), (0, 1.60, 2.62), .19, "Metal", n=16)
    export("assets/models/car_koloss.glb")


def wheel(path, r, width, knobs, rim, spokes):
    """Tyre with coarse blocks; the game puts its centre on the axle."""
    reset()
    tyre = r - .025
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=tyre, depth=width, rotation=(0, math.pi / 2, 0))
    o = done("Tyre", "Dark", True)
    m = o.modifiers.new("b", "BEVEL")
    m.width, m.segments = min(.045, width * .3), 2
    bpy.ops.object.modifier_apply(modifier="b")
    for i in range(knobs):
        a = math.tau * i / knobs
        for s in SIDES:
            t = a + (math.pi / knobs if s > 0 else 0)
            box("Knob", (s * width * .25, math.cos(t) * tyre, math.sin(t) * tyre), (width * .44, .05, math.tau * r / knobs * .52), "Dark", math.degrees(t), 0)
    tube("Rim", (-width * .5 - .004, 0, 0), (width * .5 + .004, 0, 0), rim, "Metal", n=20)
    tube("RimIn", (-width * .5 - .010, 0, 0), (width * .5 + .010, 0, 0), rim * .78, "Dark", n=20)
    for i in range(spokes):
        a = math.tau * i / spokes
        box("Spoke", (0, math.cos(a) * rim * .5, math.sin(a) * rim * .5), (width + .032, rim * .96, rim * .20), "Metal", math.degrees(a), 0)
    tube("Hub", (-width * .5 - .03, 0, 0), (width * .5 + .03, 0, 0), rim * .26, "Body", n=12)
    export(path)


def wheels():
    wheel("assets/models/desert_wheel.glb", .35, .27, 16, .20, 6)
    wheel("assets/models/bike_wheel.glb", .35, .115, 22, .265, 9)


def big_wheel():
    wheel("assets/models/big_bike_wheel.glb", .35, .19, 18, .225, 10)


ALL = [buggy, bike, big_bike, raid, truck, wheels, big_wheel]
wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for make in ALL:
    if not wanted or make.__name__ in wanted:
        make()
