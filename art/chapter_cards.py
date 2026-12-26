"""Original cut-line engravings for the three local card sets.

Run with Python, then run scripts/generate_assets.gd and the normal Godot import.
The old nineteen engravings and their generated plates are never edited here.
"""

from pathlib import Path
from math import cos, sin, pi
from itertools import count

ROOT = Path(__file__).resolve().parents[1]
INK, BONE, SHADE, BLOOD = "#211913", "#e4ca94", "#a37a49", "#792921"
CUT_IDS = count()


def path(d, fill=INK, width=2):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{width}"/>'


def cut(d, width=2, color=BONE):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"/>'


def body(d, tone=SHADE):
    plate = f"edge_{next(CUT_IDS)}"
    return (
        path(d, tone, 4)
        + f'<defs><clipPath id="{plate}"><path d="{d}"/></clipPath></defs>'
        + f'<g clip-path="url(#{plate})">'
        + f'<path d="{d}" transform="translate(-7 -8)" fill="none" stroke="{INK}" stroke-width="14" opacity=".75"/>'
        + f'<path d="{d}" transform="translate(4 5)" fill="none" stroke="{BONE}" stroke-width="4" opacity=".9"/>'
        + f'<path d="{d}" fill="url(#cutlines)" stroke="none"/></g>'
        + f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="2"/>'
    )


def circle(x, y, radius, fill=INK, width=2):
    return f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{fill}" stroke="{INK}" stroke-width="{width}"/>'


def ellipse(x, y, rx, ry, fill=INK):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{INK}" stroke-width="2"/>'


def group(art, x=0, y=0, scale=1, rotate=0):
    return f'<g transform="translate({x} {y}) rotate({rotate}) scale({scale})">{art}</g>'


def skull(x=0, y=0, scale=1):
    art = body("M-35-32Q-50-69-12-79 22-89 43-58L38-25 23-10 20 24-19 27-23-8Z", BONE)
    art += path("M-31-45Q-12-61-5-42L-12-24-29-28ZM9-45Q27-63 34-45L30-29 12-25ZM-3-19-13-5 8-7Z")
    art += cut("M-13 6v18M-3 5v21M8 5v18M-28-63-13-68 1-66M9-73 1-55 8-47", 2, INK)
    return group(art, x, y, scale)


def hood(x=0, y=0, scale=1, face=True):
    art = body("M0-96Q-47-87-60-25L-49 14-71 65Q-13 95 69 61L46 10 54-23Q42-83 0-96Z")
    art += path("M0-71Q-32-53-33-15L-15 33 11 38 32 7 28-36Z")
    art += cut("M-42-34Q-44 12-26 48M34-30 30 18 42 46M-58 58-25 70 13 68")
    if face:
        art += group(skull(), 0, 7, .61)
    return group(art, x, y, scale)


def robe(d, folds):
    return body(d) + cut(folds, 3) + cut(folds, .9, INK)


def mushroom(x, y, scale=1, lean=0):
    art = body("M-16 0-18 77-37 111Q1 127 43 108L21 77 17-2Z", BONE)
    art += cut("M-6 7-5 79-19 106M7 16 11 84 27 109", 2, INK)
    art += body("M-94 1Q-84-58-30-80 17-105 59-66 89-41 100 0L64 15 27 7-7 19-43 9-75 18Z")
    for x0 in range(-72, 81, 13):
        art += cut(f"M{x0} 0Q{x0*.5:.1f}-24 {x0*.23:.1f}-57", 1.6)
    art += cut("M-72-25Q-38-81 17-78M36-72 61-52M-85 4-48 1-10 8 25-2 64 7 86 0", 3)
    for x0, y0, r in [(-34, -42, 7), (15, -56, 9), (57, -22, 6), (-65, -12, 4)]:
        art += ellipse(x0, y0, r, r*.65, BONE)
    return group(art, x, y, scale, lean)


def roots(x=0, y=0, scale=1):
    art = ""
    for side in (-1, 1):
        art += cut(f"M0 0Q{side*26} 30 {side*70} 38T{side*115} 72M{side*48} 31Q{side*39} 56 {side*66} 78M{side*80} 47l{side*28}-9", 5, INK)
        art += cut(f"M{side*4} 9Q{side*37} 37 {side*81} 45", 1.5)
    return group(art, x, y, scale)


def wing(x, y, scale=1, mirror=False, feathered=False):
    art = body("M0 94Q-17 1 11-71L53-107 44-58 90-103 77-45 125-78 102-17 144-33 113 31 66 66Z")
    for i in range(8):
        a = i / 7
        art += cut(f"M{8+a*17:.1f} {70-a*75:.1f}Q{50+a*20:.1f} {45-a*78:.1f} {110-a*60:.1f} {21-a*100:.1f}", 2)
    if feathered:
        art += cut("M31 49 116-5M22 30 91-35M15 5 64-61", 4)
    else:
        art += ellipse(64, -16, 16, 25, BONE) + ellipse(65, -17, 7, 12, BLOOD)
    if mirror:
        art = f'<g transform="scale(-1 1)">{art}</g>'
    return group(art, x, y, scale)


def halo(x, y, radius, thorns=False):
    art = f'<circle cx="{x}" cy="{y}" r="{radius}" fill="none" stroke="{BLOOD}" stroke-width="6"/>'
    art += f'<circle cx="{x}" cy="{y}" r="{radius-8}" fill="none" stroke="{INK}" stroke-width="1.5"/>'
    if thorns:
        for i in range(13):
            a = i*2*pi/13
            px, py = x+cos(a)*radius, y+sin(a)*radius
            art += path(f"M{px:.1f} {py:.1f}l{cos(a+.5)*22:.1f} {sin(a+.5)*22:.1f} {-sin(a)*13:.1f} {cos(a)*13:.1f}Z", BLOOD)
    return art


def staff(x, y, kind="spade"):
    art = cut(f"M{x} {y}l-24 336", 13, INK) + cut(f"M{x-2} {y+10}l-23 322", 3)
    if kind == "spade":
        art += body(f"M{x-31} {y+262}l59 5-6 69-30 25-33-29Z", BONE)
    elif kind == "axe":
        art += body(f"M{x-9} {y+25}q91-55 111 15l-16 52-73-10Z", BONE)
        art += cut(f"M{x+12} {y+29}q58-20 77 12M{x+14} {y+42}l67 22", 3, INK)
    elif kind == "candle":
        art += body(f"M{x-16} {y-13}l36 3-3 73-36-3Z", BONE)
        art += path(f"M{x+2} {y-21}q-30-33 5-69 27 47-5 69Z", BLOOD)
    return art


def woodland_rat():
    a = cut("M357 328Q476 310 454 409T343 460", 16, INK)
    a += cut("M365 330Q470 318 445 407T347 453", 4)
    a += body("M112 340Q97 287 168 260 219 221 301 246 370 261 381 325L354 365 318 371 301 402 268 404 276 368 206 373 179 404 148 401 156 363 126 356Z")
    a += body("M111 344 62 337 49 311 81 286 114 266 135 214 159 210 177 249 196 265 172 300Z")
    a += ellipse(144, 241, 17, 24, BONE) + circle(110, 295, 9, BLOOD)
    a += cut("M67 326 130 317M72 319 36 301M78 329 32 337M171 279Q193 304 159 339M212 279Q275 246 331 283M196 337l-14 29M250 341l-8 29", 3)
    return group(a, y=-80)


def owl():
    a = body("M174 165 159 90 219 125 283 118 347 83 331 167Q377 233 349 335L310 413 251 441 194 409 163 328Q136 223 174 165Z")
    a += body("M174 201Q148 284 194 382L236 349 215 214ZM315 204Q370 264 319 386L279 346 289 216Z", INK)
    a += cut("M185 222Q164 278 199 354M192 240 206 332M308 220Q338 276 313 351M301 241 300 325", 3)
    for x in (213, 290):
        a += ellipse(x, 191, 44, 49, BONE) + circle(x, 194, 21, INK)
        a += cut(f"M{x-18} 167l33 43M{x-21} 178l40 15", 2, SHADE)
    a += path("M244 209 262 209 253 247Z", BONE)
    a += cut("M224 284l29 18 27-24M228 316l25 16 25-22M230 349l23 13 21-19M219 400l-4 30m12-29 1 25M279 401l7 28m-15-26 1 25", 4)
    return a


def wolf():
    a = body("M115 255 185 217 238 204 305 221 371 198 411 221 392 268 365 299 389 372 362 441 326 444 345 367 310 316 262 326 209 301 169 339 148 421 106 434 127 337 122 292Z")
    a += body("M135 257 98 228 49 217 36 191 80 167 105 145 121 96 151 139 185 115 174 169 202 201 171 240Z", BONE)
    a += path("M96 173 121 158 135 175 117 189Z") + path("M44 195 63 187 68 200Z")
    a += cut("M74 218l63-14M151 176l15 30M182 242Q244 214 291 249M198 272l59 19M332 254 352 278M151 328l-13 54M350 332l15 39", 4)
    a += cut("M386 212Q441 151 464 175L451 245 412 277", 20, INK)
    for x, y in [(163, 243), (214, 218), (258, 228), (310, 245), (365, 285), (182, 291)]:
        a += group(roots(), x, y, .26, -60)
    return a


def stag():
    a = body("M177 267Q256 229 320 266L352 312 331 353 324 443 301 461 280 452 299 353 245 360 224 447 203 462 181 450 198 348 165 317Z")
    a += body("M181 279 150 232 147 187 182 161 204 172 226 226 224 272Z", BONE)
    a += path("M154 199 177 191 186 203 168 210Z") + cut("M156 227 184 232 194 216", 3, INK)
    for side in (-1, 1):
        a += cut(f"M183 169Q{183+side*35} 131 {183+side*47} 96T{183+side*76} 40M{183+side*39} 117l{side*37}-17 {side*9}-37M{183+side*59} 75l{-side*25}-15 {-side*1}-29", 10, INK)
        a += cut(f"M183 165Q{183+side*32} 128 {183+side*45} 96", 2)
    a += cut("M190 281Q230 252 271 271M197 307 243 326 306 305M218 350l-7 69M313 355l-5 73", 3)
    a += halo(303, 206, 44)
    return a


def boar():
    a = body("M80 285Q72 223 151 200L229 171 314 190 387 234 399 303 363 342 348 420 309 433 305 409 321 340 234 346 203 419 162 429 155 411 176 337 119 332 99 348 52 326 39 294Z")
    a += body("M96 261 61 246 40 270 42 312 78 324 115 306 153 261 139 221 113 205Z", BONE)
    a += path("M103 259 123 246 131 258 115 269Z")
    a += body("M74 313Q51 300 61 271 26 301 55 335 78 341 91 318Z", BONE)
    a += cut("M168 239Q263 197 349 259M159 278Q240 253 306 286M202 318l47 8", 4)
    a += cut("M160 205Q190 142 288 160T392 218", 10, INK)
    for x, y in [(168, 189), (206, 167), (251, 158), (298, 166), (345, 183)]:
        a += path(f"M{x} {y}l-7-28 25 22Z")
    return a


def bear():
    a = body("M146 182Q88 220 107 325L83 419 111 454 157 451 178 351 203 337 290 341 315 441 360 451 391 431 363 321Q398 222 346 180Z")
    a += body("M165 172 139 122 149 79 183 75 207 98 280 99 308 71 343 82 353 119 330 172 296 205 210 211Z", BONE)
    a += ellipse(174, 107, 12, 16, INK) + ellipse(322, 108, 13, 16, INK)
    a += path("M180 144 211 146 222 160 194 164ZM279 148l30-6-4 19-23 4Z")
    a += ellipse(246, 184, 37, 26, SHADE) + path("M225 168 260 167 250 186 236 187Z")
    a += path("M196 240Q241 205 294 244L307 302 275 331 210 322 178 285Z")
    for i in range(4):
        x, y = 206+i*22, 254+sin(i)*10
        a += cut(f"M{x} {y}l13-8 14 8v16l-14 8-13-8Z", 2)
    a += cut("M141 223Q116 259 136 302M340 219Q370 263 344 303M139 362l-15 63M337 361l13 65", 5)
    return a


def sporeling():
    a = mushroom(245, 220, 1.55, -8)
    a += path("M211 277q8-11 16 0l-2 25-14 1ZM261 270q9-12 17 1l-2 25-15-2Z")
    for x, y, r in [(96, 182, 8), (380, 150, 6), (403, 281, 10), (138, 344, 5), (329, 73, 4)]:
        a += circle(x, y, r, SHADE) + cut(f"M{x} {y+14}v16", 1.3, INK)
    return a


def cap_widow():
    a = robe("M215 179Q165 218 150 300L119 439 157 464 221 453 281 475 374 451 348 326 309 213Z",
             "M201 238Q167 343 153 429M226 249 210 390 229 445M283 231 307 371 336 441M251 306l13 99")
    a += mushroom(252, 173, 1.8)
    a += path("M221 210 246 204 241 236 225 238ZM270 205 291 208 282 238 267 234Z")
    a += cut("M228 245v34M275 246v30M245 290v18", 4, BLOOD)
    return a


def eel():
    a = body("M80 378Q110 279 213 286T366 342Q418 365 407 302 401 248 314 219 238 188 249 130 256 84 303 91 266 105 283 137 312 176 369 190 474 224 452 339 437 424 357 390 274 349 198 342 135 335 105 409Z", BONE)
    a += body("M226 151 207 119 217 70 259 42 297 64 303 104 277 151 245 166Z")
    a += path("M227 95 241 80 252 94 241 109Z", BLOOD)
    a += cut("M276 91 293 84M230 139 260 127 283 112M100 372Q150 305 224 317T364 367Q438 398 425 312 414 247 323 230", 4)
    for x, y, dx, dy in [
        (109.4, 366.5, 5.4, 4.5), (122.4, 352.5, 4.8, 5.1), (136.0, 341.1, 4.1, 5.6), (150.2, 332.0, 3.3, 6.2),
        (165.2, 325.4, 2.3, 6.6), (180.8, 321.1, 1.3, 6.9), (197.3, 319.3, .3, 7), (214.5, 319.8, -.7, 7),
        (232.5, 322.5, -1.3, 6.9), (250.6, 326.3, -1.6, 6.8), (268.4, 330.9, -1.9, 6.7), (286.0, 336.3, -2.2, 6.6),
        (303.3, 342.5, -2.5, 6.5), (320.4, 349.5, -2.8, 6.4), (337.2, 357.3, -3.1, 6.3), (353.8, 365.9, -3.4, 6.1),
    ]:
        a += cut(f"M{x} {y}l{dx} {dy}", 1.5, INK)
    return a


def lantern_moth():
    a = wing(271, 243, 1.45) + wing(242, 243, 1.45, True)
    a += body("M246 141 264 141 282 274 266 376 249 399 233 354 233 235Z", BONE)
    a += cut("M248 161Q222 114 193 102M263 160Q286 109 316 91", 5, INK)
    a += ellipse(257, 296, 28, 42, BLOOD)
    a += cut("M247 269Q229 297 252 327M261 270 267 314", 4)
    return a


def shelf_keeper():
    a = robe("M181 176 153 267 113 450 174 469 227 447 300 472 395 448 350 331 323 196Z",
             "M185 261 149 423M214 253 193 403 210 444M300 266 337 428M259 298l5 106")
    for x, y, s, r in [(212, 153, .86, -15), (307, 213, .72, 18), (169, 308, .7, -22), (314, 359, .76, 19)]:
        a += mushroom(x, y, s, r)
    a += body("M193 324Q251 353 307 322L295 365 266 379 263 420 285 434 220 435 242 419 240 380 205 366Z", BONE)
    a += path("M254 275Q231 302 250 315 279 319 254 275Z", BLOOD)
    return a


def crown():
    a = ""
    for x, y, s, r in [(123, 241, 1.12, -23), (381, 250, 1.12, 24), (252, 182, 1.43, -3)]:
        a += mushroom(x, y, s, r)
    a += body("M177 386 196 343 238 358 261 326 281 360 323 344 337 393 311 427 199 423Z", BONE)
    a += cut("M197 390l24 7 36-9 37 10 24-9M216 374l-3 17M257 360v27M299 375v16", 3, INK)
    return a


def grave_digger():
    a = staff(391, 92)
    a += robe("M185 181 138 245 109 376 74 441 119 460 185 446 239 471 330 447 299 334 314 252 276 191Z",
             "M172 238 149 344 113 429M195 270 180 407 211 444M250 249 275 383 293 432")
    a += hood(221, 130, .85)
    a += body("M277 246 319 279 373 234 386 253 329 311 288 306Z", BONE)
    a += cut("M366 236l15 5m-20 2 17 6m-20 2 14 8", 2, INK)
    a += body("M55 455 414 456 450 487 42 487Z", SHADE)
    return a


def shroud_widow():
    a = robe("M190 160Q126 242 100 443L178 473 254 453 330 474 406 448 345 264 302 172Z",
             "M178 253 140 429M203 242 195 408 214 444M300 250 349 426M276 292 289 413")
    a += hood(245, 135, 1.05, False)
    a += body("M176 257Q223 228 310 259L358 407 306 449 206 429 155 357Z", BONE)
    a += cut("M188 279Q247 256 299 278M191 296 317 332M203 331 325 374M214 367 300 420M245 282 257 416", 2, INK)
    a += path("M222 304q14-17 28 1l-5 21-21-3ZM270 317q15-16 24 6l-7 19-19-10Z")
    return a


def tomb_moth():
    a = body("M164 167V104Q256 35 348 107V386L316 422H188L163 391Z", BONE)
    a += cut("M180 178V114Q253 61 331 119V374M194 125h114M193 356h125M211 151h87", 3, INK)
    a += wing(270, 245, 1.08) + wing(244, 246, 1.08, True)
    a += body("M246 188 263 188 275 300 257 355 238 302Z", BLOOD)
    a += cut("M246 199 228 170M264 199l25-36", 4, INK)
    return a


def pit_leech():
    a = body("M69 393Q169 355 253 374T446 397L422 445 360 426 274 443 196 423 104 448Z", INK)
    a += body("M125 387Q101 269 212 261 296 255 322 303 361 366 395 316 429 255 368 223 301 186 315 137L350 111 373 143 363 176Q492 228 450 329 410 416 332 370 286 343 268 311 235 285 191 311 156 336 177 391Z", BONE)
    a += ellipse(345, 140, 38, 51, INK) + ellipse(345, 140, 23, 35, BLOOD)
    for i in range(12):
        a0 = i*pi/6
        a += cut(f"M{345+cos(a0)*23:.1f} {140+sin(a0)*35:.1f}l{-cos(a0)*10:.1f} {-sin(a0)*12:.1f}", 3)
    a += cut("M147 374Q119 290 211 281 285 277 313 326T406 351M367 200Q454 252 422 306", 3, INK)
    return a


def crow():
    a = wing(270, 235, 1.28, feathered=True) + wing(239, 235, 1.28, True, True)
    a += body("M238 161 277 151 306 176 294 208 284 266 304 345 269 390 225 367 217 275 231 230 216 199Z")
    a += body("M275 164 322 181 280 191Z", BONE) + circle(263, 178, 7, BLOOD)
    a += cut("M242 236 254 334M269 239 276 335M238 370l-5 43m40-35 8 35", 4)
    a += skull(254, 447, .65)
    return a


def bell_keeper():
    a = robe("M177 185 134 272 103 449 156 468 240 452 326 469 393 449 339 297 307 187Z",
             "M175 261 142 426M208 284 199 414 219 443M303 269 338 420")
    a += hood(241, 146, 1.02)
    a += cut("M373 42Q343 190 378 314", 10, INK) + cut("M370 49Q345 192 375 305", 2)
    a += body("M283 242 323 252 351 222 368 230 363 256 329 284 289 279Z", BONE)
    a += body("M107 340Q108 283 139 280 173 286 173 342L185 360Q144 381 95 358Z", BONE)
    a += circle(139, 374, 11, SHADE) + cut("M119 300 112 344M130 294l-3 55M155 301l5 44", 3, INK)
    return a


def bone_page():
    a = skull(258, 146, .86)
    a += body("M214 176 185 234 174 300 203 337 192 423 163 449 198 463 226 445 245 352 261 343 284 433 315 458 346 453 313 416 296 328 327 284 306 218 291 179Z", BONE)
    a += cut("M224 191Q255 207 287 192M222 214l63 4M218 239l68 4M215 266l75 3M212 295l70 5M252 207v99", 5, INK)
    a += body("M96 209 173 186 227 230 209 329 155 385 97 330Z")
    a += cut("M112 221 170 204 210 237 194 317 155 360 113 320ZM159 221v107M133 253h53", 5)
    return a


def skull_watch():
    a = body("M145 419V178Q151 66 257 45 367 76 369 176V422L339 450H176Z", BONE)
    a += path("M173 413V184Q179 104 254 79 339 107 342 181V416Z")
    a += skull(256, 221, 1.55)
    a += body("M187 275 325 277 346 407 299 438 203 424 167 394Z")
    a += cut("M199 302 218 397M225 297 242 412M285 302 281 414M313 304 318 396", 4)
    a += circle(229, 151, 6, BLOOD) + circle(285, 151, 6, BLOOD)
    a += staff(388, 121, "candle")
    return a


def marrow_hound():
    a = body("M124 261 177 224 242 205 315 222 356 256 390 241 418 270 383 299 374 339 412 417 382 441 348 389 332 338 278 352 228 325 182 347 155 421 120 446 95 435 122 404 140 328 118 296Z", BONE)
    a += body("M139 267 99 250 61 245 43 220 83 194 123 181 144 142 170 177 183 209 167 244Z", BONE)
    a += path("M119 202 142 190 155 204 137 218Z") + cut("M62 227l53 3M73 221l3 13m7-16 4 15m6-17 4 14", 3, INK)
    for i in range(5):
        x = 186+i*27
        a += cut(f"M{x} {244+i%2*4}q-22 40 15 71", 10, INK)
        a += cut(f"M{x+3} {244+i%2*4}q-20 39 13 67", 3)
    a += cut("M350 246Q431 173 445 113", 15, INK) + cut("M352 245Q431 176 443 116", 4)
    a += cut("M173 321l-18 72M362 345l30 66", 3, INK)
    return a


def rib_sentinel():
    a = body("M170 174 128 264 149 388 184 423 192 459 230 461 228 420 255 395 286 423 288 462 326 457 331 420 369 382 382 260 333 176Z", BONE)
    a += skull(253, 141, 1.02)
    a += path("M208 198 296 199 324 365 255 401 186 367Z")
    for i in range(7):
        y = 212+i*22
        a += cut(f"M202 {y}Q249 {y+38} 307 {y+3}", 11)
        a += cut(f"M202 {y+4}Q249 {y+40} 307 {y+7}", 2, SHADE)
    a += cut("M255 207v164M156 269l19 94M348 267l-16 98", 10, INK)
    a += body("M208 83 224 52 243 69 264 39 284 67 306 60 313 98Z")
    return a


def crypt_headsman():
    a = staff(367, 107, "axe")
    a += robe("M193 181 145 250 113 405 78 451 132 472 222 454 291 473 366 451 334 353 302 221Z",
             "M179 270 149 425M214 256 194 404 218 441M274 285 313 426")
    a += hood(234, 134, 1.1)
    a += body("M281 258 329 302 361 282 379 295 372 315 326 335 282 312Z", BONE)
    a += cut("M348 291l24 12m-28-5 24 13", 3, INK)
    a += body("M77 448 187 448 207 482H65Z", SHADE)
    return a


def marshal():
    a = skull(263, 137, 1.17)
    a += body("M173 168 129 209 151 284 135 374 187 417 178 458 228 461 242 387 278 384 294 460 345 456 328 412 367 368 349 280 378 218 327 170Z", BONE)
    a += body("M182 196 259 229 329 192 314 342 262 376 195 339Z")
    a += cut("M203 228 258 251 306 224M199 258l59 20 47-20M206 293l52 17 43-22M258 251v80", 6)
    a += body("M213 72 211 33 234 51 254 18 274 49 300 29 302 72Z", BONE)
    a += staff(98, 102, "candle")
    return a


def wax_penitent():
    a = robe("M217 182 183 258 154 339 107 412 90 454 143 470 223 447 274 466 383 443 332 365 290 275 281 194Z",
             "M215 266 191 335 153 422M238 267 227 379 237 429M275 284 305 384 339 428")
    a += body("M219 185Q180 134 204 84 224 46 259 54 310 64 302 116L284 181 258 205Z", BONE)
    a += path("M215 106 238 111 233 129 213 124ZM264 110 290 103 286 127 267 133Z")
    a += cut("M249 75v42l-6 27 20 10M224 151l10 27m33-16-2 21M220 207v38m24-37 6 62m22-65-5 31", 4, SHADE)
    a += path("M263 54Q239 24 264 8 281 39 263 54Z", BLOOD)
    return a


def thorn_novice():
    a = robe("M192 186 142 268 121 422 88 455 148 468 239 449 305 466 393 443 337 339 306 205Z",
             "M184 262 153 425M214 274 202 410 220 439M291 276 324 421")
    a += hood(247, 132, .92)
    a += halo(247, 112, 62, True)
    a += cut("M154 244Q227 302 327 244M171 257l-2 26m36-7 11 25m26-17 5 24m35-29 16 22", 7, INK)
    a += body("M173 255 220 273 227 292 206 298 161 279ZM284 277 324 256 337 275 297 298 281 293Z", BONE)
    return a


def scourged():
    a = body("M215 164 181 195 158 263 171 330 194 358 175 425 132 449 153 468 206 456 235 369 266 371 291 451 341 465 368 445 327 423 309 343 337 275 315 198 282 169Z", BONE)
    a += body("M213 163Q185 130 206 87 223 53 261 66 304 80 291 128L274 164 246 182Z")
    a += path("M214 101 245 94 272 111 255 142 226 139Z", BONE)
    a += cut("M215 210 286 250M204 239 293 282M199 275 278 314M222 198 279 228M203 307l35 25", 7, BLOOD)
    a += cut("M216 214l64 36M205 244l79 38M202 281l67 33", 2, INK)
    a += cut("M326 241Q431 167 405 102T444 45M325 242Q458 251 439 150M325 242Q433 296 463 209", 6, INK)
    return a


def ash_pilgrim():
    a = halo(258, 144, 73)
    a += wing(293, 249, .98, feathered=True) + wing(214, 258, .98, True, True)
    a += robe("M223 198 190 279 183 362 149 441 207 458 242 428 276 455 342 443 310 354 302 264 274 197Z",
             "M222 283 211 374 194 428M254 289 250 401M284 293l23 124")
    a += hood(252, 162, .73, False)
    a += path("M231 147 270 143 264 177 243 185Z", BLOOD)
    for i in range(20):
        x, y = 95+i*17, 396+sin(i*1.3)*48
        a += cut(f"M{x} {y:.1f}l9-13", 2.5, INK)
    return a


def scar_confessor():
    a = robe("M162 192 126 287 92 448 156 468 227 449 309 472 405 449 360 280 319 191Z",
             "M167 277 137 425M203 281 188 412 215 443M305 281 336 425")
    a += hood(242, 135, 1.12)
    a += body("M161 275 204 302 228 321 215 347 184 331 149 312ZM320 277 276 303 250 325 267 350 305 329 340 311Z", BONE)
    a += body("M196 340Q254 356 314 339L302 382 270 396 269 427 290 441H221L242 425 241 397 208 383Z", BONE)
    a += cut("M182 309l27 17m-22-9 14-13m-4 19 14-13M287 324l32-19m-24 22-9-13m24 3-9-13", 3, BLOOD)
    return a


def rack_judge():
    a = body("M91 454V72H120V454ZM391 454V72H421V454ZM81 82V54H432V83Z", SHADE)
    a += circle(350, 344, 60, BONE)
    for i in range(8):
        r = i*pi/4
        a += cut(f"M350 344l{cos(r)*52:.1f} {sin(r)*52:.1f}", 5, INK)
    a += robe("M191 186 149 260 133 430 165 460 226 444 282 466 337 445 306 331 304 239 280 188Z",
             "M189 274 170 416M222 280 219 421M277 277 295 414")
    a += hood(236, 132, .97, False)
    a += body("M212 103 258 99 273 134 247 178 219 153Z", BONE)
    a += path("M220 121h12v8h-12ZM247 118h14v8h-14Z")
    a += cut("M294 269 346 304M348 302l14 12", 17, INK) + cut("M294 266 350 305", 7)
    return a


def veil_lector():
    a = robe("M174 187 139 270 112 442 169 468 245 448 311 469 393 445 342 281 308 190Z",
             "M178 275 144 428M219 278 208 421 231 444M298 278 336 427")
    a += hood(248, 136, 1.05, False)
    a += body("M213 91 281 90 291 188 216 200Z", BONE)
    a += cut("M221 101 228 184M237 100 241 188M253 101 254 185M268 100 267 182M220 131l61-5m-59 29 61-8m-59 31 59-10", 2, INK)
    a += body("M141 284 245 300 344 280 345 354 252 379 142 358Z", BONE)
    a += cut("M247 303l5 70M159 303l64 14m-64 4 64 14m-65 3 65 14M270 313l56-15m-56 33 56-15m-56 33 56-15", 3, INK)
    return a


def candle_watch():
    a = robe("M180 187 139 262 115 441 174 463 241 446 310 469 383 445 339 291 308 186Z",
             "M182 273 146 425M212 290 201 418M289 292 328 427")
    a += hood(242, 136, 1.07, False) + skull(241, 148, .66)
    a += staff(369, 138, "candle")
    a += path("M215 116Q199 92 222 64 243 99 215 116ZM252 116Q236 86 259 64 279 96 252 116Z", BLOOD)
    a += body("M288 277 336 300 365 275 382 281 372 308 338 329 289 314Z", BONE)
    return a


def hollow_cantor():
    a = halo(253, 129, 83)
    a += robe("M173 179 124 273 98 445 159 468 239 445 314 470 414 442 354 279 312 181Z",
             "M171 273 134 424M211 270 196 409 217 441M305 270 346 426")
    a += hood(249, 136, 1.12, False)
    a += ellipse(248, 131, 25, 38, BONE) + ellipse(248, 133, 16, 28, INK)
    a += cut("M164 285 136 236 147 206M330 285 357 235 346 202", 17, INK)
    a += cut("M162 283 141 237 150 209M332 283 352 238 343 204", 8)
    for side in (-1, 1):
        a += cut(f"M{250+side*75} 120l{side*47}-15M{250+side*86} 149l{side*54} 7", 5, INK)
    return a


def black_deacon():
    a = robe("M160 174 115 276 78 443 136 471 235 445 329 472 433 442 367 276 323 178Z",
             "M160 276 115 426M206 290 189 413 215 442M310 285 365 426M264 310 278 411")
    a += hood(245, 128, 1.1, False)
    a += path("M224 89 266 89 282 140 247 176 217 143Z", BONE)
    a += cut("M225 124l47 3M227 135l42 3", 3, INK)
    a += body("M309 254 330 191 320 148 330 127 339 137 346 169 352 126 363 119 365 170 374 142 386 144 378 204 353 278Z", BONE)
    a += cut("M339 189l26 11m-30 0 25 12", 3, INK)
    return a


def choir_vessel():
    a = halo(257, 176, 112, True)
    a += body("M204 146 303 146 292 194Q323 224 342 290 380 397 324 448 247 475 181 443 131 397 167 290 187 228 214 195Z", BONE)
    a += ellipse(253, 146, 51, 15, INK)
    a += cut("M209 168l85 1M205 199 301 200M182 403Q247 436 330 403M185 418Q248 446 321 421", 5, INK)
    for x, y, r in [(203, 298, -16), (255, 279, 0), (304, 299, 17)]:
        a += group(ellipse(0, 0, 20, 42, INK) + cut("M-9-26V25M4-30v56", 2), x, y, 1, r)
    a += cut("M173 297Q133 310 139 363M337 298Q379 318 367 368", 14, INK)
    return a


def altar_seraph():
    a = halo(256, 113, 64, True)
    a += wing(287, 224, 1.38, feathered=True) + wing(223, 224, 1.38, True, True)
    a += robe("M225 183 199 277 180 349 158 442 223 464 259 429 300 462 362 441 320 331 300 253 282 184Z",
             "M220 282 209 373 189 429M252 274 251 409M283 281 299 383 325 429")
    a += skull(256, 149, .69)
    a += cut("M256 194V405", 16, INK) + cut("M256 201V393", 4)
    a += body("M238 327h35l-5 64-12 38-15-35Z", BONE)
    a += cut("M223 323h65", 8, INK)
    return a


def moss_sprout():
    # A two-leaf shoot in a fist-sized knot of moss, not another mushroom.
    a = body("M112 387 139 350 187 347 206 318 250 331 291 317 323 344 373 349 399 386 376 421 338 435 286 423 248 443 207 426 157 437 117 414Z")
    for x, y, turn in [(153, 371, -25), (201, 358, 8), (295, 356, 18), (347, 379, 32)]:
        a += group(cut("M-19 21-12-9 0 1 11-22 19 13M-10 6-25-3M11-6 28-14", 4), x, y, 1, turn)
    a += body("M241 366 233 281 243 222 252 185 265 192 260 231 255 280 266 365Z", BONE)
    a += body("M245 257Q148 256 115 162L108 115Q202 112 239 174L257 219Z")
    a += body("M251 211Q257 106 348 71L399 65Q397 176 305 217L263 233Z", BONE)
    a += cut("M240 240Q184 183 122 131M211 213l-48-2M189 187l-14-36M227 232l-31 2", 4)
    a += cut("M264 215Q324 147 382 82M290 185l-2-42M315 157l37-1M340 129l-1-26", 4, INK)
    a += cut("M242 350Q228 396 184 417L169 462M237 386l-11 60-27 31M258 352Q273 407 315 431L337 470M291 413l9 54M257 405l-3 72", 9, INK)
    a += cut("M240 364Q227 408 186 423M261 367Q281 412 316 435M254 416v53", 2)
    a += cut("M154 435l-17 28-22 7M337 434l29 18 24-7M197 454l-27 7M301 459l26-4", 3, INK)
    return a


def bone_shard():
    # One broken long-bone fragment with a porous, oblique fracture.
    a = ellipse(263, 439, 150, 22, SHADE)
    a += body("M175 409Q145 383 169 348L214 268 260 183 287 123 278 92 299 65 321 102 353 95 339 139 354 160 329 184 303 242 267 315 239 363Q256 391 228 420L199 432Z", BONE)
    a += body("M278 92 299 65 321 102 353 95 339 139 354 160 329 184 302 164 287 123Z")
    a += path("M292 104 300 88 311 111 332 109 319 135 333 153 319 166 306 145Z", SHADE)
    for x, y, r in [(298, 119, 5), (311, 136, 4), (326, 115, 3), (317, 153, 5), (292, 100, 3)]:
        a += ellipse(x, y, r, r*1.35, INK)
    a += cut("M283 151Q252 222 226 277L188 352M298 193 274 245 244 282M248 300l-25 46M201 374q-21 7-11 27M217 370q20 13 3 28", 4, INK)
    a += cut("M306 180 281 204 281 225 263 242 267 260M259 274 246 300", 2, INK)
    for x, y in [(260, 183), (243, 221), (221, 263), (201, 305), (184, 346)]:
        a += cut(f"M{x} {y}l18 11m-23 1 16 10", 2, INK)
    a += path("M103 431 121 411 141 424 127 439ZM344 442l18-29 12 20-9 16Z", BONE)
    a += cut("M108 456h82M295 463h80M137 475h23", 2, INK)
    return a


def wax_effigy():
    # A small faceless votive doll: bound arms and unlit wick, no living priest.
    a = ellipse(254, 447, 143, 23, SHADE)
    a += body("M181 417 202 354 190 288 168 233 178 201 213 177 226 168 217 141Q190 94 222 59 258 26 291 61 318 92 291 139L280 166 303 178 334 211 328 243 307 289 305 358 327 418 308 446 261 437 215 450Z", BONE)
    a += cut("M239 66Q216 86 230 114L240 130M277 65q19 25 3 51M248 48l-4-20 11-15", 4, INK)
    a += body("M182 207Q204 201 225 238L255 272 286 239Q305 199 326 212L316 255 279 302 245 310 210 284 180 243Z", BONE)
    a += cut("M192 218 221 259 250 284 279 270 313 222M205 245l-11 11M218 261l-12 11M291 254l11 12", 3, INK)
    a += path("M197 278Q250 303 304 273L309 290Q254 326 199 298Z")
    a += cut("M202 284Q252 312 304 282M204 292Q251 320 305 290", 2)
    a += cut("M226 312 220 362 199 414M280 313l7 49 23 55M253 333l-5 72M234 410l-6 21M275 401l7 25", 4, INK)
    a += body("M173 419Q146 427 156 443L193 445 207 434 226 449 256 446 277 457 303 443 337 443Q362 434 335 419L313 430 280 421 256 432 222 420 203 431Z", BONE)
    a += cut("M174 435h22M232 438l20-1M286 443l17-8", 3, INK)
    a += circle(253, 192, 5, BLOOD)
    return a


ARTISTS = {
    "thicket_rat": woodland_rat, "bark_owl": owl, "moss_wolf": wolf,
    "antler_stag": stag, "bramble_boar": boar, "hollow_bear": bear,
    "sporeling": sporeling, "cap_widow": cap_widow, "root_eel": eel,
    "lantern_moth": lantern_moth, "shelf_keeper": shelf_keeper, "mycelial_crown": crown,
    "grave_digger": grave_digger, "shroud_widow": shroud_widow, "tomb_moth": tomb_moth,
    "pit_leech": pit_leech, "ossuary_crow": crow, "bell_keeper": bell_keeper,
    "bone_page": bone_page, "skull_watch": skull_watch, "marrow_hound": marrow_hound,
    "rib_sentinel": rib_sentinel, "crypt_headsman": crypt_headsman, "ossuary_marshal": marshal,
    "wax_penitent": wax_penitent, "thorn_novice": thorn_novice, "scourged": scourged,
    "ash_pilgrim": ash_pilgrim, "scar_confessor": scar_confessor, "rack_judge": rack_judge,
    "veil_lector": veil_lector, "candle_watch": candle_watch, "hollow_cantor": hollow_cantor,
    "black_deacon": black_deacon, "choir_vessel": choir_vessel, "altar_seraph": altar_seraph,
}

SACRIFICE_ARTISTS = {
    "moss_sprout": moss_sprout, "bone_shard": bone_shard, "wax_effigy": wax_effigy,
}


def document(art, width=512, height=512):
    defs = f'''<defs><pattern id="cutlines" width="19" height="23" patternUnits="userSpaceOnUse"
      patternTransform="rotate(-27)"><path d="M1 0v16m0 4v3M5 0v23M9 2v17M14 0v10m0 4v9M18 0v19"
      fill="none" stroke="{INK}" stroke-width=".7" opacity=".7"/>
      <path d="M0 4l9 5m2 1 8 4M3 19l11 4" fill="none"
      stroke="{INK}" stroke-width=".6" opacity=".35"/></pattern></defs>'''
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}"
      viewBox="0 0 {width} {height}">{defs}<g stroke-linecap="round"
      stroke-linejoin="round">{art}</g></svg>\n'''


def book_scene(faction, left, right, center):
    a = path("M36 58 423 47 804 61 808 977 405 990 35 980Z", "#d4b985", 3)
    a += cut("M51 75H788V962H51Z", 2, INK)
    if faction in ("thicket", "mycelium"):
        for side in (-1, 1):
            x = 420 + side*330
            a += body(f"M{x} 941Q{x-side*60} 702 {x+side*7} 290L{x-side*40} 97 {x+side*32} 83Q{x+side*10} 463 {x+side*48} 925Z")
            a += cut(f"M{x} 892Q{x-side*25} 576 {x+side*18} 183M{x} 361l{-side*61}-126 {-side*53}-43", 7)
        a += roots(420, 816, 2.1)
    elif faction in ("diggers", "bone_guard"):
        for x in (100, 628):
            a += body(f"M{x} 844V274Q{x+52} 181 {x+110} 271V848Z", BONE)
            a += path(f"M{x+19} 818V285Q{x+52} 224 {x+92} 284V819Z")
        for y in range(244, 921, 93):
            a += cut(f"M65 {y}h82M693 {y+11}h86", 3, INK)
        a += body("M229 818 600 817 652 885 177 887Z", BONE)
    else:
        a += halo(420, 299, 180, True)
        for x in (103, 676):
            a += group(staff(0, 0, "candle"), x, 385, .8)
        a += body("M186 849H659L689 930H155Z", BONE)
        a += cut("M216 866h411M196 903h452", 4, INK)
    # One setting, with three different silhouettes sharing its ground plane.
    a += group(ARTISTS[left](), 68, 447, .66, -4)
    a += group(ARTISTS[right](), 441, 454, .66, 4)
    a += group(ARTISTS[center](), 172, 257, 1.0)
    a += cut("M82 945Q251 925 424 947T765 942", 3, INK)
    return document(a, 840, 1040)


def faction_seal(kind):
    # Miniature emblems have a single readable outer contour.
    marks = {
        "thicket": stag, "mycelium": crown, "diggers": grave_digger,
        "bone_guard": rib_sentinel, "penitents": thorn_novice, "faceless_clergy": hollow_cantor,
    }
    return document(group(marks[kind](), 22, 13, .92))


def main():
    global CUT_IDS
    CUT_IDS = count()
    cards = ROOT / "art/cards"
    cards.mkdir(parents=True, exist_ok=True)
    for name, artist in ARTISTS.items():
        (cards / f"{name}.svg").write_text(document(artist()), encoding="utf-8")
    books = ROOT / "assets/book"
    books.mkdir(parents=True, exist_ok=True)
    scenes = [
        ("thicket", "moss_wolf", "bark_owl", "antler_stag"),
        ("mycelium", "sporeling", "shelf_keeper", "cap_widow"),
        ("diggers", "bell_keeper", "ossuary_crow", "grave_digger"),
        ("bone_guard", "bone_page", "marrow_hound", "ossuary_marshal"),
        ("penitents", "scourged", "scar_confessor", "rack_judge"),
        ("faceless_clergy", "veil_lector", "black_deacon", "altar_seraph"),
    ]
    for kind, left, right, center in scenes:
        (books / f"{kind}.svg").write_text(book_scene(kind, left, right, center), encoding="utf-8")
        (books / f"{kind}_seal.svg").write_text(faction_seal(kind), encoding="utf-8")
    # Append only after the existing plates, scenes and emblems consumed their IDs.
    for name, artist in SACRIFICE_ARTISTS.items():
        (cards / f"{name}.svg").write_text(document(artist()), encoding="utf-8")
    print(f"Wrote {len(ARTISTS)} local and three sacrificial engravings and six book scenes with emblems")


if __name__ == "__main__":
    main()
