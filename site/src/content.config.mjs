import { defineCollection } from 'astro:content';
import { glob } from 'astro/loaders';
import { z } from 'astro/zod';

const id = ({ entry }) => entry.replace(/\.md$/, '');

// `under` — заголовок раздела, к которому относится снимок: на узком экране
// он стоит в конце этого раздела, на широком все снимки сбоку.
const shot = z.object({ name: z.string(), alt: z.string(), under: z.string() });

const pages = defineCollection({
  loader: glob({ base: './src/content/pages', pattern: '*/*.md', generateId: id }),
  schema: z.object({
    title: z.string(),
    description: z.string(),
    h1: z.string(),
    lead: z.string().optional(),
    shots: z.array(shot).default([]),
    sample: z.boolean().default(false),
  }),
});

const releases = defineCollection({
  loader: glob({ base: './src/content/releases', pattern: '*/*.md', generateId: id }),
  schema: z.object({ version: z.string(), date: z.coerce.date() }),
});

export const collections = { pages, releases };
