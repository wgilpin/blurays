---
name: Industrial Sepia
colors:
  surface: '#fdf9f1'
  surface-dim: '#dddad2'
  surface-bright: '#fdf9f1'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f7f3eb'
  surface-container: '#f1ede5'
  surface-container-high: '#ece8e0'
  surface-container-highest: '#e6e2da'
  on-surface: '#1c1c17'
  on-surface-variant: '#504442'
  inverse-surface: '#31302b'
  inverse-on-surface: '#f4f0e8'
  outline: '#827472'
  outline-variant: '#d3c3c0'
  surface-tint: '#745853'
  primary: '#271310'
  on-primary: '#ffffff'
  primary-container: '#3e2723'
  on-primary-container: '#ae8d87'
  inverse-primary: '#e3beb8'
  secondary: '#75584d'
  on-secondary: '#ffffff'
  secondary-container: '#fed7ca'
  on-secondary-container: '#795c51'
  tertiary: '#1d1815'
  on-tertiary: '#ffffff'
  tertiary-container: '#322c29'
  on-tertiary-container: '#9c938f'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#ffdad4'
  primary-fixed-dim: '#e3beb8'
  on-primary-fixed: '#2b1613'
  on-primary-fixed-variant: '#5b403c'
  secondary-fixed: '#ffdbce'
  secondary-fixed-dim: '#e4beb2'
  on-secondary-fixed: '#2b160f'
  on-secondary-fixed-variant: '#5b4137'
  tertiary-fixed: '#ece0dc'
  tertiary-fixed-dim: '#cfc4c0'
  on-tertiary-fixed: '#201a18'
  on-tertiary-fixed-variant: '#4c4542'
  background: '#fdf9f1'
  on-background: '#1c1c17'
  surface-variant: '#e6e2da'
typography:
  h1:
    fontFamily: Inter
    fontSize: 40px
    fontWeight: '700'
    lineHeight: '1.1'
    letterSpacing: -0.02em
  h2:
    fontFamily: Inter
    fontSize: 32px
    fontWeight: '600'
    lineHeight: '1.2'
    letterSpacing: -0.01em
  h3:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: '1.3'
    letterSpacing: '0'
  body-lg:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '400'
    lineHeight: '1.6'
    letterSpacing: '0'
  body-md:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: '1.5'
    letterSpacing: '0'
  label-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '600'
    lineHeight: '1'
    letterSpacing: 0.05em
  caption:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '500'
    lineHeight: '1.4'
    letterSpacing: '0'
spacing:
  unit: 4px
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 40px
  gutter: 24px
  margin: 32px
---

## Brand & Style

This design system is built on a foundation of utilitarian nostalgia, blending the warmth of aged paper with the precision of industrial design. It targets professionals who value high-focus environments and tactile, structured layouts. The personality is grounded, intellectual, and reliable.

The design style is a hybrid of **Minimalism** and **Brutalism**, refined for modern digital interfaces. It employs high-contrast typography and subtle structural borders to create clear hierarchies without relying on aggressive shadows or modern gradients. The aesthetic avoids sterile digital whites in favor of a cohesive, warm-toned environment that reduces eye strain and evokes a sense of longevity and archival quality.

## Colors

The palette is strictly anchored in sepia and coffee tones. 
- **Primary:** A deep, high-contrast "Dark Chocolate" used for core branding, primary actions, and critical text.
- **Secondary:** A "Roasted Coffee" tone used for secondary actions and active states.
- **Neutral/Background:** "Aged Paper" and "Pale Sand" tones replace all whites. These provide a soft, non-reflective surface that feels physical.
- **Functional:** Borders and dividers utilize a slightly darker "Dusty Brown" to maintain the industrial grid without breaking the warmth of the aesthetic.

## Typography

This design system utilizes **Inter** exclusively to emphasize its utility-focused and industrial nature. The typography relies on weight and scale rather than color variety. 

Headlines are set with tighter letter spacing and heavy weights to create a "printed press" feel. Body text uses generous line heights to ensure readability against the warm background. Labels and metadata should be rendered in uppercase with increased letter spacing to mimic industrial technical drawings and blueprints.

## Layout & Spacing

The layout follows a **Fixed Grid** philosophy to maintain a sense of structural permanence. All components and layouts are built on a 4px baseline grid. 

Sections should be clearly delineated by subtle borders (`#D1C7BB`) rather than whitespace alone, reinforcing the industrial, modular feel. Content is typically organized into a 12-column grid for desktop, with rigid 24px gutters. Elements should feel "slotted" into the interface, prioritizing clear alignment over fluid movement.

## Elevation & Depth

This design system avoids traditional shadows to maintain its flat, industrial aesthetic. Depth is communicated through **Tonal Layers** and **Subtle Outlines**:

1.  **Level 0 (Base):** The main background (`#F5F1E9`).
2.  **Level 1 (Surface):** Secondary containers or sidebars (`#EFEBE2`) using a 1px border.
3.  **Level 2 (Interactive):** Active elements that use a slightly darker fill or a high-contrast primary fill.
4.  **Level 3 (Overlay):** Modals and menus use a sharp 2px border in Dark Chocolate to "pop" from the page, rather than using blurs or soft shadows.

## Shapes

The shape language is strictly **Sharp (0px)**. To reinforce the industrial and utilitarian narrative, all buttons, inputs, cards, and containers must have square corners. This architectural approach emphasizes precision and strength. Occasional use of 45-degree "clipped" corners can be used for specialized UI elements like status tags or decorative corner accents to further the technical aesthetic.

## Components

-   **Buttons:** Rectangular with no radius. Primary buttons are solid Dark Chocolate with Aged Paper text. Secondary buttons are outlined with Dark Chocolate text.
-   **Input Fields:** Use a slightly darker surface (`#EFEBE2`) with a bottom-only or full 1px border. Placeholder text should be a muted coffee brown.
-   **Cards:** Defined by 1px borders. No shadows. Header areas of cards should have a subtle background tint to separate them from the body content.
-   **Chips/Tags:** Small, rectangular, and use the Label-MD typography. Use secondary background tones for a subtle, embedded look.
-   **Lists:** Separated by horizontal rules. Use a high-contrast hover state where the entire row background shifts to a pale tan.
-   **Checkboxes/Radios:** Sharp-edged squares. When checked, they should be filled with Dark Chocolate.
-   **Data Grids:** High-density layouts with visible vertical and horizontal lines, echoing technical ledgers or blueprints.
