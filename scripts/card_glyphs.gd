extends RefCounted

const DROP := '<path d="M0-15C-3-6-14 3-13 12c1 18 27 18 26 0C13 3 3-6 0-15Z" fill="#792921" stroke="#51251e" stroke-width="1.5"/><path d="M-6 7q-5 10 2 13" fill="none" stroke="#c58e68" stroke-width="2"/>'
const BLADE := '<g transform="translate(91 828) rotate(18)" stroke="#211913"><path d="M0-47-9-28-6 15H6l3-43Z" fill="#211913" stroke-width="2"/><path d="M0-32v43" stroke="#e4ca94" stroke-width="2"/><path d="M-18 17q18-6 36 0M0 18v24" fill="none" stroke-width="6"/><path d="M-6 43h12l-6 8Z" fill="#211913"/></g>'
const HEART := '<path d="M549 803C532 784 512 806 526 825l23 24 23-24c14-19-6-41-23-22Z" fill="#792921" stroke="#51251e" stroke-width="2"/><path d="M530 808q-4 6 1 11" fill="none" stroke="#c58e68" stroke-width="2"/>'
const EXTRA_SEALS := {
	"colony": '<path d="M-39-5Q-33-36 0-38 34-34 40-5L12 3 10 34H-11L-12 3ZM-28-3-7-19M0-5v-21M27-3 8-19M-28 37-6 28M28 37 7 28M-25 34v-9m50 9v-9" stroke-width="4"/><circle cx="-28" cy="21" r="5" stroke-width="3"/><circle cx="27" cy="20" r="5" stroke-width="3"/>',
	"armor": '<path d="M-31-31 0-42 32-30 27 16 0 42-28 15ZM-18-22 0-29 18-21 15 10 0 26-15 10M-26-8l24 8 28-8M-23 8-1 16 24 7M0-29v54" stroke-width="4"/>',
	"penance": '<path d="M-22-35 22 36M-29-31l14-8M14 40l16-9M-14-26Q24-37 33-12L15-1M-4-10l20 3M5 9l18-1M-30 1l14-2M-22 16l12-3M-10 30l9-4" stroke-width="4"/><path d="M-30 24c-9 13-9 21 0 22 11-2 8-11 0-22Z" fill="#792921" stroke-width="2"/>',
}
const DIGITS: Array[String] = [
	"M18-1C-5-1-5 49 18 49S41-1 18-1ZM18 4C6 4 6 44 18 44S30 4 18 4Z",
	"M4 10 19-1h5v45h10v4H5v-4h11V8L6 14Z",
	"M1 12C2-5 35-6 35 12c0 12-23 23-26 30h21l3-9h4l-2 15H0v-6c5-12 27-22 27-31C27 1 10 1 8 12l-2 5H1Z",
	"M2 3C23-8 43 7 28 22c20 13 3 35-22 25l-5-4V32h4l3 9c17 11 29-10 11-14h-8v-5h6C34 18 25-3 8 7l-3 8H2Z",
	"M22-1h7v31h8v5h-8v9h6v4H14v-4h8v-9H0v-6ZM22 8 6 30h16Z",
	"M5 0h30l-2 7H10L8 22C36 9 48 43 23 49 12 52 3 47 0 42V31h4l3 10c17 12 28-13 9-17l-10 4H1Z",
	"M32 0v5C15 1 9 15 8 23 20 10 40 20 36 36 34 48 22 52 11 47-5 40-3 17 8 6 14 0 23-3 32 0ZM9 29C6 48 30 49 29 32 28 21 14 20 9 29Z",
]
