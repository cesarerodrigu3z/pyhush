import type { Route } from "./+types/home";
import { Welcome } from "../welcome/welcome";

export function meta({}: Route.MetaArgs) {
  return [
    { title: "PyHush" },
    { name: "description", content: "Welcome to PyHush!" },
  ];
}

export default function Home() {
  return <Welcome />;
}
